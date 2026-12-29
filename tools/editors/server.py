#!/usr/bin/env python3
"""Local game content editor. Binds only to loopback and writes validated content."""
import argparse
import base64
import copy
import hashlib
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import io
import json
import math
from pathlib import Path
import re
import secrets
import tempfile
import threading
import os
import sys
import subprocess
import shutil
from urllib.parse import parse_qs, urlparse
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
GAME = ROOT / 'Game'
WEB = Path(getattr(sys,'_MEIPASS',Path(__file__).resolve().parent))/'editors' if getattr(sys,'frozen',False) else Path(__file__).resolve().parent
if getattr(sys,'frozen',False):
    ROOT=next((p for p in Path(sys.executable).resolve().parents if (p/'Game/project.godot').is_file()),ROOT)
    GAME=ROOT/'Game'
def tool_root():return Path(sys.executable).resolve().parent if getattr(sys,'frozen',False) else WEB
def projects_file():
    return Path(os.environ.get('LOCALAPPDATA',Path.home()/'.local/share'))/'MetroEditor/projects.json' if getattr(sys,'frozen',False) else WEB/'.projects.local.json'
SERVICE = {}
DESKTOP_STATE = None
DESKTOP_ACTION = None
CATEGORIES = {'supplies','power','materials','documents'}
ITEMS = {'computer','water','ration','meds','aaa','car_battery','powercore','copper','circuit','steel_plate','bolts','tire','engine','tools','book','relic'}
ID = re.compile(r'^[a-z][a-z0-9_-]{0,63}$')

def read(path): return json.loads(Path(path).read_text(encoding='utf-8'))
def atomic(path, value):
    path = Path(path); path.parent.mkdir(parents=True,exist_ok=True)
    text = json.dumps(value,ensure_ascii=False,indent=2)+'\n' if not isinstance(value,str) else value
    with tempfile.NamedTemporaryFile('w',encoding='utf-8',dir=path.parent,delete=False) as file:
        file.write(text); temp = file.name
    os.replace(temp,path)
def require(ok, message):
    if not ok: raise ValueError(message)
def number(value, low, high):
    return isinstance(value,(int,float)) and not isinstance(value,bool) and math.isfinite(value) and low <= value <= high
def integer(value, low, high): return number(value,low,high) and int(value)==value
def resource(path):
    require(isinstance(path,str) and path.startswith('res://'),'资源路径必须以 res:// 开头')
    resolved = (GAME/path[6:]).resolve()
    require(resolved.is_relative_to(GAME.resolve()),'资源必须位于 Game 内')
    return resolved

def art_sprites():
    for path in [GAME/'assets/source/temp/manifest.json',ROOT/'Game/assets/source/temp/manifest.json']:
        if path.is_file():return read(path).get('sprites',[])
    return []

def catalog(name,key):
    path=GAME/'content'/(name+'.json')
    return read(path if path.exists() else ROOT/'Game/content'/(name+'.json')).get(key,[])
def item_ids(): return {name for v in catalog('items','items') for name in [v['id'],v.get('runtime_id',v['id']),*v.get('aliases',[])]}
def upsert_catalog(name,key,data):
    entries=catalog(name,key);old=next((e for e in entries if e['id']==data['id']),None)
    if old is not None: entries[entries.index(old)]=data
    else:entries.append(data)
    atomic(GAME/'content'/(name+'.json'),{'version':1,key:entries})
ITEM_LOCK=threading.RLock()
def validate_permits(entries):
    by_id={key:item for item in entries for key in item_names(item)}
    used=set()
    for item in entries:
        key=item.get('required_permit','')
        if key=='' or item.get('deleted'):continue
        cert=by_id.get(key) if isinstance(key,str) else None
        require(cert is not None and not cert.get('deleted') and cert.get('enabled',True)
                and not cert.get('required_permit') and cert['id'] not in used,
                f"{item['id']} 的许可 ID 无效或重复：{key}")
        used.add(cert['id'])
        for obj in (item,cert):
            require(obj.get('width')==obj.get('height')==1 and 'storage' not in obj.get('tags',[])
                    and obj.get('active_use',{}).get('action','none')=='none',
                    f"{obj['id']} 须占一格，不能配置储物或主动使用效果")

def save_item(raw):
    data=copy.deepcopy(raw);original=data.pop('_original_id',None)
    with ITEM_LOCK:
        entries=catalog('items','items')
        old=next((e for e in entries if e['id']==(original if original is not None else data.get('id'))),None)
        require(original is None or original=='' or old is not None,'原物品已变化，请重新读取目录')
        reserved={name for e in entries if e is not old for name in [e['id'],e.get('runtime_id',e['id']),*e.get('aliases',[])]}
        require(data.get('id') not in reserved,'物品ID重复或已被旧ID映射占用')
        data['runtime_id']=old.get('runtime_id',old['id']) if old else data.get('id')
        aliases=set(old.get('aliases',[])) if old else set()
        if old and old['id']!=data.get('id'):aliases.add(old['id'])
        aliases.discard(data.get('id'));data['aliases']=sorted(aliases)
        validate_item(data)
        if old:entries[entries.index(old)]=data
        else:entries.append(data)
        validate_permits(entries)
        atomic(GAME/'content/items.json',{'version':1,'items':entries})
    return data

def validate_texture(path,optional=False):
    if optional and not path:return
    file=resource(path);require(file.is_file() and file.suffix.lower()=='.png','请选择工程内PNG或上传素材')
def validate_enemy(data):
    require(isinstance(data,dict) and ID.fullmatch(data.get('id','')) and isinstance(data.get('name'),str) and data['name'],'怪物ID或名称无效')
    require(isinstance(data.get('enabled',True),bool),'启用状态无效')
    sprite=data.get('sprite',{});validate_texture(sprite.get('texture',''))
    require(integer(sprite.get('frames'),1,64) and number(sprite.get('fps'),0.1,60),'动画帧数/帧率无效')
    with Image.open(resource(sprite['texture'])) as image: require(image.width%int(sprite['frames'])==0,'横向帧条宽度必须能被帧数整除')
    for key in ['width','height','collision_width','collision_height']:require(number(sprite.get(key),1,1024),'显示或碰撞尺寸无效')
    movement=data.get('movement',{})
    for key in ['patrol_speed','chase_speed']:require(number(movement.get(key),0,2000),'移动速度无效')
    for key in ['patrol_min','patrol_max','wait_seconds','chase_seconds']:require(number(movement.get(key),0.05,60),'移动/停留时间无效')
    require(movement['patrol_min']<=movement['patrol_max'],'最短巡逻时间不能大于最长时间')
    alert=data.get('alert',{})
    for key in ['cone_length','circle_radius']:require(number(alert.get(key),0,4096),'警觉距离无效')
    require(number(alert.get('cone_angle'),0,360),'视锥角度无效')
    for key in ['visual_gain','sound_gain','decay_per_second']:require(number(alert.get(key),0,100),'警觉增减量无效')
    attack=data.get('attack',{})
    require(number(attack.get('jump_height',24),0,256),'扑起高度无效')
    for key in ['range','speed']:require(number(attack.get(key),0,4096),'攻击距离/速度无效')
    for key in ['duration','recovery']:require(number(attack.get(key),0.05,60),'攻击时间无效')
    require(number(attack.get('time_penalty'),0,90) and number(attack.get('slow_seconds'),0,60) and number(attack.get('slow_multiplier'),0.05,1),'攻击效果无效')
def validate_binding(data):
    if 'texture_binding' not in data:return
    binding=data['texture_binding']
    require(isinstance(binding,dict) and all(number(binding.get(k),-4096 if k in ['x','y'] else 0.01,4096) for k in ['x','y','width','height']) and number(binding.get('rotation',0),-360,360),'贴图绑定位置、尺寸或角度无效')

def item_names(item):
    return [item['id'],item.get('runtime_id',item['id']),*item.get('aliases',[])]

def validate_storage(storage):
    require(isinstance(storage,dict) and integer(storage.get('width'),1,16) and integer(storage.get('height'),1,16),'储物格尺寸须为1～16')

def validate_item(data):
    require(isinstance(data,dict) and ID.fullmatch(data.get('id','')) and isinstance(data.get('name'),str) and data['name'],'物品ID或名称无效')
    require(integer(data.get('width'),1,8) and integer(data.get('height'),1,8),'物品占格必须为1～8')
    require(number(data.get('price'),0,1000000) and integer(data.get('rarity'),0,3) and data.get('category') in CATEGORIES|{'none'},'物品价格、稀有度或类别无效')
    tags=data.get('tags',[])
    require(isinstance(tags,list) and all(isinstance(tag,str) and ID.fullmatch(tag) for tag in tags) and len(tags)==len(set(tags)),'物品标签须为不重复的有效标识')
    if 'storage' in tags:validate_storage(data.get('storage'))
    else:require(data.get('storage') is None,'配置储物空间前须启用储物类标签')
    effect=data.get('active_use',{'action':'none','amount':1})
    require(isinstance(effect,dict) and effect.get('action') in ('none','drink','eat','heal') and number(effect.get('amount',1),1,100),'主动使用效果无效')
    if 'cells' in data:
        cells=data['cells']
        require(isinstance(cells,list) and 0<len(cells)<=64 and all(isinstance(c,list) and len(c)==2 and integer(c[0],0,data['width']-1) and integer(c[1],0,data['height']-1) for c in cells) and len({tuple(c) for c in cells})==len(cells),'不规则占位格无效、为空或重复')
    validate_binding(data)
    validate_texture(data.get('texture',''))
def conditions(value):
    require(isinstance(value,dict),'条件必须是对象')
    allowed={'stations','day_min','day_max','account_min','account_max','debt_min','debt_max','has_items','flags_all','flags_none','blackout'}
    require(set(value)<=allowed,'未知条件字段')
    for key,term in value.items():
        if key=='stations': require(isinstance(term,list) and set(term)<=set(read(GAME/'content/stations.json')),'条件站点无效')
        elif key in ('flags_all','flags_none'): require(isinstance(term,list) and all(isinstance(x,str) and 0<len(x)<=128 for x in term),'标记条件须为字符串数组')
        elif key=='has_items': require(isinstance(term,dict) and all(k in item_ids() and integer(v,1,1000) for k,v in term.items()),'物品条件无效')
        elif key=='blackout': require(isinstance(term,bool),'停电条件须为布尔值')
        else: require(number(term,0,1000000),'数值条件超出范围')

def network_document():
    path=GAME/'content/network_map.json'
    return read(path if path.exists() else ROOT/'Game/content/network_map.json')

def network_revision():
    path=GAME/'content/network_map.json'
    return hashlib.sha256((path if path.exists() else ROOT/'Game/content/network_map.json').read_bytes()).hexdigest()

def station_map():
    return network_document()

def validate_network(data):
    require(isinstance(data,dict) and data.get('version')==1,'线路图版本无效')
    canvas=data.get('canvas',{})
    require(all(number(canvas.get(k),200,8000) for k in ('width','height')),'画布尺寸须为200～8000')
    def vector(value,low=-8000,high=8000):
        return isinstance(value,list) and len(value)==2 and all(number(v,low,high) for v in value)
    stations=data.get('stations',{})
    require(isinstance(stations,dict) and 1<=len(stations)<=500,'站点数量须为1～500')
    for name,entry in stations.items():
        require(isinstance(name,str) and 0<len(name)<=40 and isinstance(entry,dict),'站点名称无效')
        require(vector(entry.get('position'),0,8000) and vector(entry.get('label',[]),-500,500),'站点位置或文字偏移无效')
    # Existing gameplay references and save destinations must remain resolvable.
    require(set(read(GAME/'content/stations.json'))<=set(stations),'已有游戏站点不能删除或更名；可从线路移除连接节点')
    lines=data.get('lines',[]);require(isinstance(lines,list) and len(lines)<=100,'线路最多100条')
    numbers=set()
    for line in lines:
        require(isinstance(line,list) and len(line)==3 and integer(line[0],1,999) and line[0] not in numbers,'线路编号须为1～999且不可重复');numbers.add(line[0])
        require(isinstance(line[1],str) and re.fullmatch(r'[0-9a-fA-F]{6}',line[1]),'线路颜色须为六位色值')
        route=line[2];require(isinstance(route,list) and 2<=len(route)<=1000,'每条线路至少两个节点，最多1000个')
        require(all((point in stations if isinstance(point,str) else vector(point,0,8000)) for point in route),'线路引用了不存在的站点或无效坐标')
        stops=[point for point in route if isinstance(point,str)]
        unique=stops[:-1] if len(stops)>1 and stops[0]==stops[-1] else stops
        require(len(unique)==len(set(unique)),'同一线路不可重复经过同一站点（首尾闭环除外）')
    textures=data.get('textures',[]);require(isinstance(textures,list) and len(textures)<=100,'地图贴图最多100张')
    ids=set()
    for image in textures:
        require(isinstance(image,dict) and ID.fullmatch(image.get('id','')) and image['id'] not in ids,'贴图ID无效或重复');ids.add(image['id'])
        validate_texture(image.get('texture',''))
        require(vector(image.get('position')) and vector(image.get('size'),1,8000),'贴图位置或尺寸无效')
        require(number(image.get('rotation',0),-360,360) and number(image.get('opacity',1),0,1) and isinstance(image.get('visible',True),bool),'贴图旋转、透明度或显示状态无效')

def save_network(data,revision):
    with NETWORK_LOCK:
        require(revision==network_revision(),'线路图已被其他窗口修改，请重新读取后再编辑')
        validate_network(data)
        atomic(GAME/'content/network_map.json',data)
        atomic(GAME/'content/stations.json',list(data['stations']))
        return {'ok':True,'revision':network_revision(),'definition':data}

def bridge_manifest():
    return {**SERVICE,'editor_root':str(tool_root()),'window':DESKTOP_STATE,'protocol':'metro-editor','version':1,'project':str(GAME),'network':'/api/network-map','resources':{'network':'res://content/network_map.json','stations':'res://content/stations.json','district':'res://scenes/exploration/authored/street_district.tres'},'layers':['textures','lines'],'writes':'X-Editor-Token required','runtime':'Godot reads local JSON directly; reload when reopening map'}

MAP_LAYOUT_LOCK = threading.Lock()

def map_layout_document():
    raw = (GAME/'content/metro_psd_layout.json').read_bytes()
    return {'definition':json.loads(raw),'revision':hashlib.sha256(raw).hexdigest()}

def save_map_layout(request):
    with MAP_LAYOUT_LOCK:
        previous = map_layout_document()
        require(request.get('revision')==previous['revision'],'正式地图图层已修改，请重新读取')
        candidate = request['definition']
        default = previous['definition']
        require(isinstance(candidate,dict) and isinstance(candidate.get('layers'),dict)
                and isinstance(candidate.get('stations'),dict) and candidate['stations'].keys()==default['stations'].keys(),
                '正式地图数据格式无效')
        def rect(value):
            return isinstance(value,list) and len(value)==4 and all(number(x,-20000,20000) for x in value) and min(value[2:])>0
        def tiles(values):
            require(isinstance(values,list) and len(values)<=150,'地图图层数量无效')
            for tile in values:
                require(isinstance(tile,dict) and rect(tile.get('rect')) and number(tile.get('opacity',1),0,1)
                        and isinstance(tile.get('visible',True),bool),'贴图位置、尺寸或透明度无效')
                validate_texture(tile.get('texture',''))
            return values
        layers=candidate['layers']
        rebuilt={name:tiles(layers[name]) for name in ('line_grey','station_names','station_symbols')}
        highlights=layers.get('highlight_lines')
        require(isinstance(highlights,dict) and highlights.keys()==default['layers']['highlight_lines'].keys(),'高亮线路组不匹配')
        default['layers']={**default['layers'],**rebuilt,'highlight_lines':{name:tiles(entries) for name,entries in highlights.items()}}
        for name,station in candidate['stations'].items():
            require(isinstance(station,dict),'站点热区格式无效')
            if 'hitbox' in station:
                require(rect(station['hitbox']),'站点热区尺寸无效 '+name)
                default['stations'][name]['hitbox']=station['hitbox']
            else: default['stations'][name].pop('hitbox',None)
        require(map_layout_document()['revision']==previous['revision'],'正式地图图层已变化，请重新读取')
        atomic(GAME/'content/metro_psd_layout.json',default)
        return map_layout_document()

def linked_project():
    path=projects_file()
    if path.exists():
        try:
            linked=read(path).get('active_project','')
            if isinstance(linked,str) and linked and (Path(linked)/'project.godot').is_file():return Path(linked)
        except (OSError,ValueError,AttributeError):pass
    return ROOT/'Game'

def editor_settings():
    path=GAME/'content/editor-settings.local.json'
    settings=read(path) if path.exists() else {'godot_executable':shutil.which('godot') or shutil.which('godot4') or ''}
    return {**settings,'project':str(GAME),'editor_root':str(tool_root())}

def register_project(godot_executable=None, integration=None):
    """One shared implementation of the persisted project <-> editor relationship."""
    settings=editor_settings()
    if godot_executable is not None:settings['godot_executable']=godot_executable
    settings.update(project=str(GAME),editor_root=str(tool_root()),integration=integration or SERVICE.get('kind','desktop'),protocol_version=1)
    if SERVICE:settings.setdefault('services',{})[SERVICE['kind']]=dict(SERVICE)
    atomic(GAME/'content/editor-settings.local.json',settings)
    reverse_path=projects_file()
    try:reverse=read(reverse_path) if reverse_path.exists() else {}
    except (OSError,ValueError):reverse={}
    projects=reverse.get('projects',{})
    projects[hashlib.sha256(str(GAME).encode()).hexdigest()]={'project':str(GAME),'editor_root':str(tool_root()),'godot_executable':settings.get('godot_executable',''),'services':settings.get('services',{})}
    reverse.update(version=1,active_project=str(GAME),projects=projects)
    atomic(reverse_path,reverse)
    return settings

def valid_service_url(url):
    return isinstance(url,str) and re.fullmatch(r'http://127\.0\.0\.1:[0-9]{1,5}',url) is not None and 0<int(url.rsplit(':',1)[1])<=65535

def publish_service(url, kind, connection):
    """Publish only this process's actual loopback listener and paths; never execute them."""
    import sys
    require(valid_service_url(url),'仅允许本机服务地址')
    require(connection.resolve().is_relative_to(GAME.resolve()),'连接文件必须位于工程内')
    SERVICE.clear()
    SERVICE.update(url=url,kind=kind,pid=os.getpid(),project=str(GAME),editor_root=str(tool_root()),python_executable=sys.executable,protocol='metro-editor',version=1,session_id=secrets.token_hex(16))
    register_project(integration=kind)
    atomic(connection,SERVICE)

def unpublish_service(connection):
    try:
        if read(connection).get('session_id')==SERVICE.get('session_id'):connection.unlink(missing_ok=True)
    except (OSError,ValueError):pass
    # Persistent paths remain useful after exit. Godot verifies the listener before linking.


def native_street_scenes(labels=None):
    district=GAME/'scenes/exploration/authored/street_district.tres'
    if not district.is_file():
        return {}
    text=district.read_text(encoding='utf-8')
    streets=re.search(r'^streets\s*=\s*(?:Array\[PackedScene\]\s*\()?\s*\[(.*?)\]',text,re.M|re.S)
    if not streets:
        return {}
    active=re.findall(r'ExtResource\("([^"]+)"\)',streets.group(1))
    definitions={identifier:scene for scene,identifier in re.findall(r'^\[ext_resource type="PackedScene"[^\n]* path="(res://[^"]+)" id="([^"]+)"\]',text,re.M)}
    result={}
    rooms=[]
    for identifier in active:
        scene=definitions.get(identifier)
        if not scene or not resource(scene).is_file():
            continue
        rooms.append(scene)
        room=resource(scene).read_text(encoding='utf-8')
        if labels is not None:
            display=re.search(r'^display_name\s*=\s*("(?:[^"\\]|\\.)*")',room,re.M)
            if display: labels[scene]=json.loads(display[1])
        station_instance=re.search(r'^\[ext_resource type="PackedScene"[^\n]* path="res://scenes/exploration/authored/pieces/station.tscn" id="([^"]+)"\]',room,re.M)
        if station_instance:
            pattern=rf'^\[node [^\n]*instance=ExtResource\("{re.escape(station_instance[1])}"\)[^\n]*\]\n([^\[]*)'
            for fields in re.findall(pattern,room,re.M):
                name=re.search(r'^station_name\s*=\s*("(?:[^"\\]|\\.)*")',fields,re.M)
                station=json.loads(name[1]) if name else ''
                if station: result[station]=scene
    for scene in rooms:
        if scene not in result.values():result[scene]=scene
    return result

def godot_executable():
    settings=editor_settings(); executable=settings.get('godot_executable','')
    require(isinstance(executable,str) and bool(executable),'请先在总设置填写 Godot 可执行文件路径')
    resolved=shutil.which(executable) or str(Path(executable).expanduser().resolve())
    require(Path(resolved).is_file(),'Godot 可执行文件不存在')
    return resolved

def run_street_tool(script, *arguments):
    command=[godot_executable(),'--headless','--path',str(GAME),'--script',
             'res://scripts/exploration/'+script+'.gd','--',*arguments]
    try:
        process=subprocess.run(command,capture_output=True,encoding='utf-8',errors='replace',timeout=35,
                               env={**os.environ,'GODOT_AI_DISABLE_TELEMETRY':'true'})
    except (OSError,subprocess.TimeoutExpired) as error:
        raise ValueError('Godot 场景读取超时或启动失败') from error
    prefix='METRO_STREET_JSON '
    messages=[line[len(prefix):] for line in process.stdout.splitlines() if line.startswith(prefix)]
    require(messages,'Godot 无法读取场景，请在 Godot 打开工程并完成资源导入')
    result=json.loads(messages[-1])
    require(process.returncode==0,result.get('error','Godot 场景操作失败'))
    return result

def scene_with_uid(text, original):
    uid=re.search(rb'^\[gd_scene[^\r\n]* (uid="[^"]+")',original)
    if uid:
        text=re.sub(r'^(\[gd_scene[^\r\n\]]*?)(?: uid="[^"]+")?\]',
                    lambda match: match[1]+' '+uid[1].decode('ascii')+']',text,count=1)
    return text

def street_graph_revision(files):
    hashes={name:hashlib.sha256(data).hexdigest() for name,data in files.items()}
    return hashlib.sha256(json.dumps(hashes,sort_keys=True).encode()).hexdigest()

def street_graph(request):
    action=request.get('action','list')
    require(action in ('list','create','connect','edit','remove','layout'),'未知的关卡操作')
    if action=='create':
        require(isinstance(request.get('station'),str) and isinstance(request.get('near',''),str),'无效的站点名称')
    if action=='connect':
        require(all(isinstance(request.get(end),str) for end in ('from','to')),'无效的连接站点')
    if action in ('edit','remove'):
        require(isinstance(request.get('id'),str),'无效的连接编号')
    directory='res://scenes/exploration/authored/'
    district=directory+'street_district.tres'
    with STREET_LOCK, tempfile.TemporaryDirectory(prefix='metro-graph-') as folder:
        existing={name:resource(name).read_bytes() for name in [district,*native_street_scenes().values()]}
        revision=street_graph_revision(existing)
        if action!='list':
            require(request.get('revision')==revision,'街区或连接已变化，请重新打开街区总图')
        source=Path(folder)/'request.json'
        source.write_text(json.dumps({**request,'action':action},ensure_ascii=False),encoding='utf-8')
        result=run_street_tool('street_graph_editor',str(source),folder)
        writes={}
        for name,file in result.pop('files').items():
            require(name in existing or (action in ('create','layout') and re.fullmatch(re.escape(directory)+r'street_[0-9a-f]{16}\.tscn',name)), '不允许写入该路径')
            require(re.fullmatch(r'graph_\d+\.(tscn|tres)',file),'无效场景输出')
            writes[name]=scene_with_uid((Path(folder)/file).read_text(encoding='utf-8'),existing.get(name,b''))
        require(all(resource(name).read_bytes()==data for name,data in existing.items()),'街景已在 Godot 保存，请重新打开街区总图')
        require(all(name in existing or not resource(name).exists() for name in writes),'新关卡路径已被占用')
        saved=[]
        try:
            for name in sorted(writes,key=lambda key:key==district):
                atomic(resource(name),writes[name])
                saved.append(name)
        except OSError as error:
            for name in reversed(saved):
                if name in existing:
                    atomic(resource(name),existing[name].decode('utf-8'))
                else:
                    resource(name).unlink(missing_ok=True)
            raise ValueError('未能保存全部关卡文件') from error
        if writes:
            revision=street_graph_revision({**existing,**{name:resource(name).read_bytes() for name in writes}})
        return {**result,'revision':revision,'stations':native_street_scenes()}

STREET_IMAGE_TYPES = {'.png': 'image/png', '.svg': 'image/svg+xml'}

def preview_image(path):
    file = resource(path)
    suffix = file.suffix.lower()
    require(file.is_file() and suffix in STREET_IMAGE_TYPES, '请选择工程内的 PNG 或 SVG 贴图')
    if suffix == '.svg':
        require(file.is_relative_to((GAME/'assets').resolve()), 'SVG 贴图须位于项目 assets 目录')
    return file, STREET_IMAGE_TYPES[suffix]

def street_scene(station, changes=None, revision=None):
    path=resource(native_street_scenes().get(station,'res://'))
    require(path.is_file(),'请选择已开放的正式街景')
    with STREET_LOCK, tempfile.TemporaryDirectory(prefix='metro-street-') as folder:
        original=path.read_bytes()
        before=hashlib.sha256(original).hexdigest()
        arguments=[station]
        if changes is not None:
            require(revision==before,'场景已被其他编辑器保存，请重新读取')
            require(isinstance(changes,list) and 0 < len(changes) <= 256,'无有效的场景改动')
            for change in changes:
                require(isinstance(change,dict),'场景改动格式有误')
                if change.get('field') in ('texture','station_picture') and change.get('value'):
                    preview_image(change['value'])
            source=Path(folder)/'request.json'
            destination=Path(folder)/'street.tscn'
            source.write_text(json.dumps(changes,ensure_ascii=False),encoding='utf-8')
            arguments.extend([str(source),str(destination)])
        result=run_street_tool('street_editor_bridge',*arguments)
        require(path.read_bytes()==original,'场景已被其他编辑器保存，请重新读取')
        if changes is not None:
            require(destination.is_file(),'Godot 未保存场景')
            text=destination.read_text(encoding='utf-8')
            require(path.read_bytes()==original,'场景已被其他编辑器保存，请重新读取')
            atomic(path,scene_with_uid(text,original))
            before=hashlib.sha256(path.read_bytes()).hexdigest()
        return {**result,'revision':before}

def godot_action(data):
    settings=editor_settings(); executable=settings.get('godot_executable','')
    require(isinstance(executable,str) and bool(executable),'请先在总设置填写 Godot 可执行文件路径')
    resolved=shutil.which(executable) or str(Path(executable).expanduser().resolve())
    require(Path(resolved).is_file(),'Godot 可执行文件不存在')
    action=data.get('action','probe')
    require(action in ['probe','editor','game','preview','street-editor','dialogue-preview','dialogue-scene-editor','dialogue-scene-play'],'未知 Godot 操作')
    probe=subprocess.run([resolved,'--version'],capture_output=True,text=True,timeout=10,check=True)
    if action=='probe': return {'ok':True,'version':probe.stdout.strip(),'project':str(GAME)}
    args=[resolved,'--path',str(GAME)]
    if action=='editor': args+=['--editor']
    if action in ('dialogue-scene-editor','dialogue-scene-play'):
        scene_id = data.get('scene')
        path = DIALOGUE_SCENES[scene_id][1] if isinstance(scene_id,str) and scene_id in DIALOGUE_SCENES else dialogue_scene_path(data.get('path'))
        args += ['--editor',path] if action=='dialogue-scene-editor' else [path]
    if action in ('preview','street-editor'):
        station=data.get('station','')
        path=native_street_scenes().get(station)
        require(path is not None,'请选择已登记的正式街景')
        if action=='street-editor': args+=['--editor',path]
        else:
            target='--preview-street='+path if station.startswith('res://') else '--preview-station='+station
            args+=['--script','res://scripts/content/preview_level.gd','--',target]
    log=ROOT/'test/results/logs/content-editor-godot.log'; log.parent.mkdir(parents=True,exist_ok=True)
    draft = None
    if action=='dialogue-preview':
        book = validate_dialogue(data['definition'])
        node = data.get('node')
        line = data.get('line',0)
        require(isinstance(node,str) and node in book['nodes'] and integer(line,0,len(book['nodes'][node]['lines'])-1),'请选择要预览的台词')
        with tempfile.NamedTemporaryFile(mode='w',encoding='utf-8',suffix='.json',prefix='metro-dialogue-',delete=False) as file:
            json.dump({'definition':book,'node':node,'line':line},file,ensure_ascii=False)
            draft=Path(file.name)
        args+=['--script','res://scripts/content/preview_dialogue.gd','--','--dialogue-preview='+str(draft)]
    try:
        with log.open('ab') as output:
            process = subprocess.Popen(args,stdout=output,stderr=output,start_new_session=True)
    except OSError:
        if draft is not None: draft.unlink(missing_ok=True)
        raise
    if draft is not None:
        def discard_preview():
            process.wait()
            draft.unlink(missing_ok=True)
        threading.Thread(target=discard_preview,daemon=True).start()
    return {'ok':True,'version':probe.stdout.strip(),'log':str(log)}

STREET_LOCK = threading.Lock()
DIALOGUE_LOCK = threading.Lock()
LEGACY_DIALOGUE_SPEAKERS = {
    '你':'player', '小A':'small_a', '系统':'system', '？？？':'unknown',
    '{钼钼}':'momo', '心如止水':'still_water', '旁白':'narrator',
}
DEFAULT_DIALOGUE_PORTRAIT = 'res://assets/textures/characters/player_portrait.png'
DEFAULT_NPC_PORTRAIT = 'res://assets/textures/characters/npc_placeholder.png'
DIALOGUE_SCENES = {
    'portrait': ('立绘对白', 'res://scenes/ui/cabin_dialogue.tscn'),
    'radio': ('随行字幕', 'res://scenes/ui/exploration_subtitle.tscn'),
    'computer': ('车厢电脑', 'res://scenes/ui/pasocol_desktop.tscn'),
    'cabin': ('车厢剧情交互', 'res://scenes/exploration/authored/cabin_artwork.tscn'),
    'zone': ('街景剧情触发区', 'res://scenes/exploration/authored/pieces/story_zone.tscn'),
}
DIALOGUE_SCENE_PREVIEWS = {
    'cabin': 'res://assets/textures/ui_carriage/carriage_base.png',
    'computer': 'res://assets/textures/ui_pasocol/desktop_bg.png',
}

def dialogue_scene_path(path):
    require(isinstance(path,str) and path.startswith('res://scenes/') and path.endswith('.tscn'), '请填写工程 scenes/ 内的 .tscn 路径')
    target = resource(path)
    require(target.is_relative_to((GAME/'scenes').resolve()) and target.is_file(), '剧情场景文件不存在')
    return 'res://' + target.relative_to(GAME.resolve()).as_posix()

def upgrade_dialogue(data):
    characters = data.setdefault('characters', {})
    for node in data['nodes'].values():
        overrides = node.pop('overrides', {})
        for index, sentence in enumerate(node['lines']):
            if isinstance(sentence,str):
                speaker, sep, text = sentence.partition('｜')
                if not sep:
                    speaker, text = '旁白', speaker
                character = LEGACY_DIALOGUE_SPEAKERS.get(speaker)
                if not character:
                    character = 'legacy_'+hashlib.sha256(speaker.encode()).hexdigest()[:12]
                entry = {'name':speaker}
                if character not in ('narrator','system','small_a'):
                    entry['portrait'] = DEFAULT_DIALOGUE_PORTRAIT if character == 'player' else DEFAULT_NPC_PORTRAIT
                characters.setdefault(character,entry)
                sentence = {'character':character,'text':text}
            settings = {**overrides.get(str(index),{}),**sentence.get('presentation',{})}
            if settings: sentence['presentation'] = settings
            node['lines'][index] = sentence
    characters.setdefault('narrator',{'name':'旁白'})
    return data

def dialogue_document():
    raw = (GAME/'content/dialogue.json').read_bytes()
    definition = upgrade_dialogue(json.loads(raw))
    definition['editor_quests'] = read(GAME/'content/quests.json')['quests']
    revision = hashlib.sha256(raw + (GAME/'content/quests.json').read_bytes()).hexdigest()
    return {'definition':definition, 'revision':revision,
            'layout':read(GAME/'content/dialogue_layout.json'),
            'scenes':[{'id':key, 'name':name, 'path':path, 'preview':DIALOGUE_SCENE_PREVIEWS.get(key,'')}
                      for key,(name,path) in DIALOGUE_SCENES.items()]}

def validate_dialogue(data):
    require(isinstance(data,dict) and data.get('version') == 1, '剧情文件版本不匹配')
    if 'editor_quests' in data:
        quests = data['editor_quests']
        require(isinstance(quests,list),'任务目录需要列表')
        ids = set()
        for quest in quests:
            require(isinstance(quest,dict) and isinstance(quest.get('id'),str) and ID.fullmatch(quest['id']) and quest['id'] not in ids,'任务 ID 无效或重复')
            ids.add(quest['id'])
            for field in ('title','unlock'):
                require(isinstance(quest.get(field),str) and quest[field].strip(),'任务缺少 '+field)
            require(isinstance(quest.get('complete',''),str),'完成条件需要文字')
            require('repair_level' in quest or bool(quest.get('complete')),'请设置任务完成条件')
            if 'repair_level' in quest: require(integer(quest['repair_level'],1,10),'检查汽修目标等级')
        for quest in quests:
            require(isinstance(quest.get('requires',[]),list) and all(key in ids and key!=quest['id'] for key in quest.get('requires',[])),'前置任务不存在')
    scenes = data.get('editor_scenes', [])
    require(isinstance(scenes,list) and len(scenes) <= 100, '场景目录格式无效')
    paths = set(path for _,path in DIALOGUE_SCENES.values())
    for scene in scenes:
        require(isinstance(scene,dict) and isinstance(scene.get('name'),str) and scene['name'].strip(), '请填写场景名称')
        path = dialogue_scene_path(scene.get('path'))
        require(path not in paths, '场景已登记')
        paths.add(path)
        validate_texture(scene.get('preview',''),True)
    nodes = data.get('nodes')
    require(isinstance(nodes,dict) and nodes and isinstance(data.get('events'),list), '需要剧情节点和入口列表')
    cast = data.get('characters')
    require(isinstance(cast,dict) and 'narrator' in cast,'需要角色目录和旁白')
    for key,character in cast.items():
        require(ID.fullmatch(key) and isinstance(character,dict) and isinstance(character.get('name'),str) and character['name'].strip(),'角色编号或名字无效')
        validate_texture(character.get('portrait',''),True)
        animations=character.get('animations',{})
        require(isinstance(animations,dict) and len(animations)<=24,'角色动画格式无效')
        require(character.get('default_animation','') in ('',*animations),'默认动画不存在')
        for animation_id,animation in animations.items():
            require(ID.fullmatch(animation_id) and animation_id!='none' and isinstance(animation,dict),'动画 ID 无效')
            require(number(animation.get('fps'),0.5,60),'动画帧率应为 0.5–60')
            frames=animation.get('frames')
            require(isinstance(frames,list) and 1<=len(frames)<=128,'动画需要 1–128 帧 PNG')
            for frame in frames:validate_texture(frame)
    require(number(data.get('charactersPerSecond'),0,300) and number(data.get('autoSeconds'),0,120),'检查打字速度和自动换句时间')
    # The first three choices return to gameplay. Only the station story can
    # run these operations, and ordinary branches still require a real target.
    terminal_choices = ('stay', 'leave', 'take_medicine')
    choice_actions = terminal_choices + ('deliver_medicine', 'receive_mail_module', 'install_mail')
    def rule(r, label, choice=False):
        require(isinstance(r,dict),label+' 条件格式无效')
        for key in ('all','any','none','set','clear','also'):
            values = r.get(key,[])
            require(isinstance(values,list) and all(isinstance(k,str) and k.strip() for k in values),label+' 条件需要字符串列表')
        for key in ('pause','enabled','once','flip','show_portrait'):
            require(isinstance(r.get(key,False),bool),label+' '+key+' 必须是开关')
        for key in ('speed','auto','seconds','cooldown_days','scale','font_size','cycle'):
            if key in r: require(number(r[key],0,100000),label+' 数值无效 '+key)
        for key in ('portrait_x','portrait_y'):
            if key in r: require(number(r[key],-4096,4096),label+' 坐标无效')
        if 'texture' in r:
            require(isinstance(r['texture'],str) and r['texture'].startswith('res://assets/'),'仅限项目内贴图')
            validate_texture(r['texture'])
        if 'conditions' in r: conditions(r['conditions'])
        require(r.get('action','') in ('','give_demo_cell','use_gift','take_cell','organize','feed','credit','resend') or (choice and r.get('action') in choice_actions),label+' 未知动作')
    layout = read(GAME/'content/dialogue_layout.json')
    limits = {'x':(0,1280-layout['width']), 'y':(42,720-layout['height']),
              'text_x':(0,layout['width']-140), 'text_y':(0,layout['height']-65),
              'opacity':(0,1), 'portrait_x':(-4096,4096), 'portrait_y':(-4096,4096),
              'npc_x':(-4096,4096), 'npc_y':(-4096,4096),
              'portrait_scale':(0.1,3), 'npc_scale':(0.1,3)}
    def presentation(settings, label):
        require(isinstance(settings,dict),label+' 对白框布局无效')
        for mode,values in settings.items():
            require(mode in ('with_portrait','without_portrait') and isinstance(values,dict),label+' 布局模式无效')
            for key,value in values.items():
                require(key in layout[mode] and number(value,*limits[key]),label+' 布局数值无效 '+key)
    for key,node in nodes.items():
        require(re.fullmatch('[a-zA-Z0-9_-]{1,48}',key) and isinstance(node,dict), '节点编号只使用英文、数字、横线或下划线')
        rule(node,key)
        presentation(node.get('presentation',{}),key)
        if 'partner' in node:
            require(isinstance(node['partner'],str) and node['partner'] in cast and node['partner'] not in ('player','narrator','system'),key+' 对话对象无效')
        require(node.get('style') in ('radio','portrait','message'),key+' 演出类型无效')
        require(isinstance(node.get('title'),str) and node['title'].strip(),key+' 缺少标题')
        lines=node.get('lines')
        require(isinstance(lines,list) and lines,key+' 至少需要一句台词')
        for index,line in enumerate(lines,1):
            label = f'{key} 第 {index} 句'
            require(isinstance(line,dict) and isinstance(line.get('character'),str) and line['character'] in cast,label+' 需要选择角色')
            require(isinstance(line.get('text'),str) and line['text'].strip(),label+' 缺少台词')
            settings=line.get('presentation',{})
            rule(settings,label)
            require(settings.get('animation','') in ('','none',*cast[line['character']].get('animations',{})),label+' 选择的动画不存在')
        for prop in ('next','input','wait','guide','focus'):
            require(isinstance(node.get(prop,''),str),key+' 需要文字 '+prop)
        require(node.get('input','') in ('','阿锈','钼钼'),key+' 命名目标无效')
        require(not node.get('next') or node['next'] in nodes,key+' 下一节点不存在')
        for group in ('branches','choices'):
            require(isinstance(node.get(group,[]),list),key+' 跳转需要列表')
            for edge in node.get(group,[]):
                rule(edge,key,group=='choices')
                if edge.get('action') in terminal_choices:
                    require(edge.get('next') == '',key+' 操作结束后应返回游戏')
                else:
                    require(edge.get('next') in nodes,key+' 分支目标不存在')
                if group=='choices': require(isinstance(edge.get('label'),str) and edge['label'].strip(),key+' 选项没有文字')
    for ev in data['events']:
        rule(ev,'事件')
        require(ev.get('id') in nodes and isinstance(ev.get('trigger'),str) and ev['trigger'].strip(),'入口节点或触发时机无效')
        require(number(ev.get('priority'),-9999,9999),'检查优先级')
    return data

def save_dialogue(data):
    with DIALOGUE_LOCK:
        current = dialogue_document()
        require(data.get('revision') == current['revision'],'文件已被其他人修改，请先保留草稿并重新打开。')
        definition = validate_dialogue(data['definition'])
        nodes = definition['nodes']
        new_segments = nodes.keys() - current['definition']['nodes'].keys()
        if new_segments:
            pending = [event['id'] for event in definition['events']]
            reachable = set()
            while pending:
                key = pending.pop()
                if key in reachable:
                    continue
                reachable.add(key)
                node = nodes[key]
                if node.get('next'):
                    pending.append(node['next'])
                pending.extend(edge['next'] for group in ('branches','choices') for edge in node.get(group,[]) if edge['next'])
            orphaned = sorted(new_segments - reachable)
            require(not orphaned,'新增对话段必须接入某一幕：'+'、'.join(orphaned))
        quests = definition.pop('editor_quests', None)
        old_quests = (GAME/'content/quests.json').read_bytes()
        try:
            if quests is not None: atomic(GAME/'content/quests.json', {'quests':quests})
            atomic(GAME/'content/dialogue.json',definition)
        except OSError:
            atomic(GAME/'content/quests.json',json.loads(old_quests))
            raise
        return dialogue_document()

class Handler(BaseHTTPRequestHandler):
    token=''
    def log_message(self,*args): pass
    def respond(self,value,code=200):
        data=json.dumps(value,ensure_ascii=False).encode(); self.send_response(code); self.send_header('Content-Type','application/json; charset=utf-8'); self.send_header('Cache-Control','no-store'); self.send_header('Content-Length',str(len(data))); self.end_headers(); self.wfile.write(data)
    def do_GET(self):
        route=urlparse(self.path)
        try:
            if route.path=='/api/dialogue':return self.respond(dialogue_document())
            if route.path=='/api/network-map':return self.respond({'definition':network_document(),'revision':network_revision()})
            if route.path=='/api/map-layout':return self.respond(map_layout_document())
            if route.path=='/api/bridge':return self.respond(bridge_manifest())
            if route.path=='/api/settings':return self.respond({'settings':editor_settings(),'service':dict(SERVICE)})
            if route.path=='/api/project':
                labels={}
                streets=native_street_scenes(labels)
                return self.respond({'enemies':catalog('enemies','enemies'),'items':catalog('items','items'),'art':art_sprites(),'station_map':station_map(),'settings':editor_settings(),'token':self.token,'stations':read(GAME/'content/stations.json'),'native_streets':streets,'street_labels':labels,'characters':dialogue_document()['definition']['characters'],'categories':{'supplies':'生活补给','power':'电力用品','materials':'工业材料','documents':'文书旧物'}})
            if route.path=='/api/street':
                station=parse_qs(route.query).get('station',[''])[0]
                return self.respond(street_scene(station))
            if route.path=='/api/street-graph': return self.respond(street_graph({'action':'list'}))
            if route.path=='/asset':
                path,mime=preview_image(parse_qs(route.query).get('path',[''])[0])
                data=path.read_bytes()
            else:
                file={'/':'index.html','/dialogue.js':'dialogue.js','/editor.js':'editor.js','/style.css':'style.css','/enhancements.js':'enhancements.js','/catalogs.js':'catalogs.js','/network_editor.js':'network_editor.js','/geometry_editor.js':'geometry_editor.js','/save_sessions.js':'save_sessions.js','/street_editor.js':'street_editor.js','/street_graph.js':'street_graph.js'}.get(route.path)
                if not file: return self.respond({'error':'未找到'},404)
                path=WEB/file; data=path.read_bytes(); mime={'.html':'text/html; charset=utf-8','.js':'text/javascript; charset=utf-8','.css':'text/css; charset=utf-8'}[path.suffix]
            self.send_response(200)
            self.send_header('Content-Type',mime)
            self.send_header('Content-Length',str(len(data)))
            if mime == 'image/svg+xml':
                # Keep vector previews passive, even when opened as a document.
                self.send_header('Content-Security-Policy',"sandbox; default-src 'none'; style-src 'unsafe-inline'")
                self.send_header('X-Content-Type-Options','nosniff')
            self.end_headers()
            self.wfile.write(data)
        except (BrokenPipeError,ConnectionResetError,ConnectionAbortedError):
            return
        except (ValueError,KeyError,TypeError,FileNotFoundError) as error: self.respond({'error':str(error)},400)
    def do_POST(self):
        try:
            require(self.headers.get('X-Editor-Token')==self.token,'编辑令牌无效，请刷新页面')
            length=int(self.headers.get('Content-Length','0')); require(0<length<=16*1024*1024,'请求体过大或为空')
            data=json.loads(self.rfile.read(length))
            if self.path=='/api/street':
                require(isinstance(data.get('changes'),list),'缺少场景改动')
                return self.respond(street_scene(data['station'],data['changes'],data.get('revision')))
            if self.path=='/api/street-graph': return self.respond(street_graph(data))
            if self.path=='/api/dialogue':return self.respond(save_dialogue(data))
            if self.path in ['/api/desktop/show','/api/desktop/close']:
                require(DESKTOP_ACTION is not None,'当前服务不是独立编辑器程序')
                DESKTOP_ACTION(self.path.rsplit('/',1)[1]);return self.respond({'ok':True})
            if self.path=='/api/network-map':return self.respond(save_network(data.get('definition'),data.get('revision')))
            if self.path=='/api/map-layout':return self.respond(save_map_layout(data))
            if self.path=='/api/network-image':
                require(ID.fullmatch(data.get('id','')),'贴图ID无效')
                image=Image.open(io.BytesIO(base64.b64decode(data.get('data','').split(',')[-1],validate=True)))
                require(0<image.width*image.height<=16*1024*1024,'图片尺寸过大')
                path='res://assets/maps/'+data['id']+'.png';target=resource(path);target.parent.mkdir(parents=True,exist_ok=True);image.convert('RGBA').save(target)
                return self.respond({'ok':True,'texture':path,'size':list(image.size)})
            if self.path=='/api/enemy':validate_enemy(data);upsert_catalog('enemies','enemies',data);return self.respond({'ok':True})
            if self.path=='/api/item':return self.respond({'ok':True,'item':save_item(data)})
            if self.path=='/api/catalog/archive':
                name=data.get('catalog');require(name in ['items','enemies'],'目录无效')
                key={'building_templates':'templates'}.get(name,name);entries=catalog(name,key)
                target=next((v for v in entries if v['id']==data.get('id')),None);require(target is not None,'条目不存在')
                target['deleted']=bool(data.get('deleted',True));target['enabled']=not target['deleted']
                atomic(GAME/'content'/(name+'.json'),{'version':1,key:entries});return self.respond({'ok':True})
            if self.path=='/api/content-image':
                require(ID.fullmatch(data.get('id','')) and data.get('kind') in ['enemies','items','characters'],'素材ID/类型无效')
                image=Image.open(io.BytesIO(base64.b64decode(data['data'].split(',')[-1],validate=True))).convert('RGBA')
                require(image.width*image.height<=16*1024*1024 and image.getchannel('A').getbbox() is not None,'图片过大或完全透明')
                suffix=data['kind']+'/'+data['id']+'.png';source=GAME/'assets/source/temp/custom'/suffix;runtime=GAME/'assets/textures/temp/custom'/suffix
                source.parent.mkdir(parents=True,exist_ok=True);runtime.parent.mkdir(parents=True,exist_ok=True);image.save(source);image.save(runtime)
                return self.respond({'ok':True,'texture':'res://assets/textures/temp/custom/'+suffix})
            if self.path=='/api/link':
                require(isinstance(data.get('project'),str) and Path(data['project']).resolve()==GAME.resolve(),'项目不匹配')
                require(isinstance(data.get('godot_executable'),str) and len(data['godot_executable'])<=1024,'Godot路径无效')
                return self.respond({'ok':True,'settings':register_project(data['godot_executable'])})
            if self.path=='/api/settings':
                require(isinstance(data.get('godot_executable'),str) and len(data['godot_executable'])<=1024,'Godot路径无效')
                register_project(data['godot_executable'],integration=SERVICE.get('kind','browser'))
                return self.respond({'ok':True,'settings':editor_settings()})
            if self.path=='/api/godot': return self.respond(godot_action(data))
            self.respond({'error':'未找到'},404)
        except (ValueError,KeyError,TypeError,OSError,subprocess.SubprocessError) as error: self.respond({'error':str(error)},400)

def main():
    global GAME
    parser=argparse.ArgumentParser(description=__doc__); parser.add_argument('--connection-file',type=Path); parser.add_argument('--port',type=int,default=8765); parser.add_argument('--no-browser',action='store_true'); parser.add_argument('--project',type=Path,default=None); args=parser.parse_args()
    if not args.no_browser:
        import desktop
        return desktop.main(['--project',str(args.project)] if args.project else [])
    GAME=(args.project or linked_project()).resolve()
    require((GAME/'project.godot').is_file(),'项目目录内找不到 project.godot')
    Handler.token=secrets.token_urlsafe(24)
    server=ThreadingHTTPServer(('127.0.0.1',args.port),Handler)
    url=f'http://127.0.0.1:{server.server_port}'; print('Metro editors: '+url,flush=True)
    connection=(args.connection_file or GAME/'.godot/metro_browser_connection.json').resolve()
    publish_service(url,'browser',connection)
    try: server.serve_forever()
    except KeyboardInterrupt: pass
    finally:
        server.server_close();unpublish_service(connection)
if __name__=='__main__': raise SystemExit(main())
