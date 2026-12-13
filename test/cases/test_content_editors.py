"""Author content through editor API, then run it in an isolated Godot project copy."""
import base64
import copy
import importlib.util
import json
import os
import re
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import threading
import unittest
from unittest.mock import patch
import urllib.error
import urllib.request

ROOT=Path(__file__).resolve().parents[2]
spec=importlib.util.spec_from_file_location('content_editor',ROOT/'tools/editors/server.py')
editor=importlib.util.module_from_spec(spec)
sys.path.insert(0,str(ROOT/'tools/editors'))
try:
    spec.loader.exec_module(editor)
finally:
    sys.path.pop(0)

class ContentEditors(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory(prefix='metro-editors-')
        self.game=Path(self.temp.name)/'Game'
        shutil.copytree(ROOT/'Game/content',self.game/'content')
        shutil.copytree(ROOT/'Game/assets/textures',self.game/'assets/textures')
        shutil.copytree(ROOT/'Game/assets/maps',self.game/'assets/maps')
        self.original=editor.GAME;editor.GAME=self.game
    def tearDown(self):
        editor.GAME=self.original;self.temp.cleanup()
    def customer(self):
        customer=copy.deepcopy(editor.read(self.game/'content/customers.json')['customers'][0])
        customer.update(faction='red',id='editor_test',name='编辑器客户',base_budget=77,weight=1000,buy_categories=['supplies'],sell_categories=['documents'])
        customer['buy_item_weights']={'supplies':{'water':1,'ration':0}}
        customer['stories']=[dict(id='test_story',name='分支测试',priority=20,once=True,conditions={'day_min':1,'has_items':{'water':1}},start='greeting',nodes={
            'greeting':dict(speaker='编辑器客户',text='先聊聊再交易。',choices=[dict(text='听消息',next='thanks',conditions={},effects={'affection':3,'trust':5}),dict(text='先告别',next='',conditions={})]),
            'thanks':dict(effects={'affection':7,'trust':6},speaker='编辑器客户',text='谢谢你听我说。',set_flags=['editor_story_done'],next='more',choices=[]),
            'more':dict(speaker='编辑器客户',text='还有第二个问题。',choices=[dict(text='继续聊',next='last',conditions={}),dict(text='暂时告别',next='',conditions={})]),
            'last':dict(speaker='编辑器客户',text='本次见面结束。',choices=[])})]
        customer['stories'].append(dict(id='explore_followup',name='跨日探索后续',contexts=['exploration'],after=[dict(npc='editor_test',story='test_story',days=1)],conditions={'affection_min':10,'trust_min':11},once=True,start='hello',nodes={'hello':dict(text='昨天的消息有了后续。',effects={'affection':2,'trust':3})}))
        return customer
    def test_customer_fields_branch_validation_and_stable_order(self):
        original=editor.read(self.game/'content/customers.json')['customers']
        c=self.customer();editor.save_customer(c)
        records=editor.read(self.game/'content/customers.json')['customers']
        self.assertEqual(records[:4],original);self.assertEqual(records[4]['base_budget'],77)
        c['name']='修改客户';editor.save_customer(c)
        self.assertEqual(len(editor.read(self.game/'content/customers.json')['customers']),5)
        bad=copy.deepcopy(c);bad['stories'][0]['nodes']['greeting']['choices'][0]['next']='missing'
        with self.assertRaises(ValueError):editor.save_customer(bad)
        bad=copy.deepcopy(c);bad['stories'][0]['nodes']={'greeting':{'text':'loop','next':'greeting'}}
        with self.assertRaises(ValueError):editor.save_customer(bad)
        bad=copy.deepcopy(c);bad['texture']='res://../outside.png'
        with self.assertRaises(ValueError):editor.save_customer(bad)
    def test_official_street_actions_use_the_saved_district(self):
        shutil.copytree(ROOT/'Game/scenes/exploration/authored',self.game/'scenes/exploration/authored')
        scenes=editor.native_street_scenes()
        self.assertEqual(set(scenes),{'邮电新村','海伦路','四平路','同济大学','五角场','四川北路'})
        executable=sys.executable
        with patch.object(editor,'editor_settings',return_value={'godot_executable':executable}), patch.object(editor.subprocess,'run') as probe, patch.object(editor.subprocess,'Popen') as launch:
            probe.return_value.stdout='4.7.2'
            editor.godot_action({'action':'street-editor','station':'海伦路'})
            self.assertEqual(launch.call_args.args[0][-2:],['--editor',scenes['海伦路']])
            editor.godot_action({'action':'preview','station':'四平路'})
            self.assertNotIn('--draft-map',launch.call_args.args[0])
            with self.assertRaises(ValueError):
                editor.godot_action({'action':'preview','station':'南京东路'})
    def test_social_schema_new_ids_npcs_and_godot_interface(self):
        customer=self.customer();editor.save_customer(customer)
        duplicate=copy.deepcopy(customer);duplicate['_create']=True
        with self.assertRaises(ValueError):editor.save_customer(duplicate)
        bad=copy.deepcopy(customer);bad['faction']='unknown'
        with self.assertRaises(ValueError):editor.save_customer(bad)
        bad=copy.deepcopy(customer);bad['stories'][0]['nodes']['thanks']['effects']['trust']=101
        with self.assertRaises(ValueError):editor.save_customer(bad)
        godot=os.environ.get('METRO_GODOT')
        if godot:
            editor.atomic(self.game/'content/editor-settings.local.json',{'godot_executable':godot})
            self.assertIn('4.7',editor.godot_action({'action':'probe'})['version'])

    def test_station_map_geometry(self):
        geometry=editor.station_map()
        self.assertEqual(set(geometry['stations']),set(editor.read(self.game/'content/stations.json')))
        self.assertEqual(geometry['stations']['邮电新村']['position'],[794,235])

    def test_meeting_model_preserves_turns_and_answers(self):
        node=shutil.which('node')
        if not node:self.skipTest('Node.js required for editor model checks')
        source=(ROOT/'tools/editors/models.js').read_text()
        checks="""
const check=(ok,message)=>{if(!ok)throw Error(message)};
const story={start:'a',nodes:{a:{text:'question',next:'end',choices:[{text:'answer',next:'end',effects:{trust:3}}]},end:{text:'end',choices:[]}}};
const conversation=new MeetingDialogue(story),speech=conversation.appendSpeech('a','NPC');
check(story.nodes.a.next===speech&&story.nodes.a.choices.length===0,'continuous speech inserted before answers');
check(story.nodes[speech].choices[0].effects.trust===3,'existing answers and effects preserved');
const reply=conversation.appendReply(speech,'NPC','second answer');
check(story.nodes[speech].choices.length===2&&story.nodes[reply].text,'multiple answers lead to independent turns');
console.log('EDITOR_MODELS_OK');
"""
        result=subprocess.run([node,'-e',source+checks],capture_output=True,text=True)
        self.assertEqual(result.returncode,0,result.stderr);self.assertIn('EDITOR_MODELS_OK',result.stdout)

    def test_shared_storage_schema_and_item_tag_persistence(self):
        item=copy.deepcopy(editor.catalog('items','items')[0])
        item.update(id='storage_probe',name='储物探针',tags=['storage'],storage={'width':7,'height':6})
        saved=editor.save_item(item)
        self.assertEqual(saved['storage'],{'width':7,'height':6})
        reloaded=next(v for v in editor.catalog('items','items') if v['id']=='storage_probe')
        self.assertIn('storage',reloaded['tags'])
        renamed=editor.save_item({**reloaded,'id':'renamed_storage','_original_id':'storage_probe'})
        self.assertEqual(renamed['runtime_id'],'storage_probe')
        self.assertEqual(renamed['storage'],saved['storage'])
        for dimensions in [None,{}, {'width':0,'height':4},{'width':4,'height':17},{'width':True,'height':4},{'width':2.5,'height':4}]:
            with self.subTest(dimensions=dimensions),self.assertRaises(ValueError):editor.validate_item({**item,'storage':dimensions})
        for tags in ['storage',['storage','storage'],[42],[]]:
            with self.subTest(tags=tags),self.assertRaises(ValueError):editor.validate_item({**item,'tags':tags})
        plain={**item,'tags':[]};plain.pop('storage');editor.validate_item(plain)
        for dimensions in [{'width':1,'height':16},{'width':16,'height':1}]:editor.validate_storage(dimensions)

    def test_item_and_enemy_catalogues(self):
        item=copy.deepcopy(editor.catalog('items','items')[0]);item.update(id='editor_part',name='编辑零件',texture='res://assets/textures/temp/items/scrap_metal.png',price=17.25,width=2,height=1,category='materials',rarity=1)
        editor.validate_item(item);editor.upsert_catalog('items','items',item)
        self.assertIn('editor_part',editor.item_ids())
        bad=copy.deepcopy(item);bad['width']=0
        with self.assertRaises(ValueError):editor.validate_item(bad)
        enemy=copy.deepcopy(editor.catalog('enemies','enemies')[0]);enemy.update(id='editor_rat')
        editor.validate_enemy(enemy);editor.upsert_catalog('enemies','enemies',enemy)
        bad=copy.deepcopy(enemy);bad['movement']['patrol_min']=4;bad['movement']['patrol_max']=2
        with self.assertRaises(ValueError):editor.validate_enemy(bad)
    def test_http_api_requires_token_and_writes_validated_content(self):
        editor.Handler.token='test-token'
        server=editor.ThreadingHTTPServer(('127.0.0.1',0),editor.Handler)
        thread=threading.Thread(target=server.serve_forever,daemon=True);thread.start()
        url=f'http://127.0.0.1:{server.server_port}'
        try:
            with urllib.request.urlopen(url+'/api/project') as response:
                project=json.load(response);self.assertEqual(project['token'],'test-token');self.assertEqual(len(project['station_map']['stations']),74);self.assertIn("native_streets",project)
            request=urllib.request.Request(url+'/api/customer',data=json.dumps(self.customer()).encode(),headers={'Content-Type':'application/json'})
            with self.assertRaises(urllib.error.HTTPError):urllib.request.urlopen(request)
            request.add_header('X-Editor-Token','test-token')
            with urllib.request.urlopen(request) as response:self.assertTrue(json.load(response)['ok'])
            for deleted in [True,False]:
                request=urllib.request.Request(url+'/api/catalog/archive',data=json.dumps({'catalog':'customers','id':'editor_test','deleted':deleted}).encode(),headers={'Content-Type':'application/json','X-Editor-Token':'test-token'})
                with urllib.request.urlopen(request) as response:self.assertTrue(json.load(response)['ok'])
                saved=next(c for c in editor.catalog('customers','customers') if c['id']=='editor_test');self.assertEqual(saved['deleted'],deleted)
        finally:server.shutdown();server.server_close();thread.join()
    def test_bidirectional_editor_path_discovery(self):
        original=editor.WEB
        try:
            editor.WEB=Path(self.temp.name)/'tools/editors';editor.WEB.mkdir(parents=True)
            (self.game/'project.godot').write_text('config_version=5\n',encoding='utf-8')
            editor.atomic(editor.WEB/'.projects.local.json',{'version':1,'active_project':str(self.game),'projects':{}})
            self.assertEqual(editor.linked_project(),self.game)
            editor.atomic(self.game/'content/editor-settings.local.json',{'godot_executable':'/local/godot','custom_preference':42})
            settings=editor.register_project('/local/godot');self.assertEqual(settings['editor_root'],str(editor.WEB));self.assertEqual(settings['project'],str(self.game));self.assertEqual(settings['integration'],'desktop');self.assertEqual(settings['custom_preference'],42)
            reverse=editor.read(editor.WEB/'.projects.local.json');self.assertEqual(reverse['active_project'],str(self.game));self.assertEqual(len(reverse['projects']),1)
            (editor.WEB/'.projects.local.json').write_text('broken json',encoding='utf-8')
            self.assertEqual(editor.linked_project(),ROOT/'Game')
        finally:editor.WEB=original

    def test_item_rename_identity_and_duplicate_protection(self):
        original=copy.deepcopy(editor.catalog('items','items')[0]);old=original['id']
        renamed=editor.save_item({**original,'id':'renamed_computer','_original_id':old})
        self.assertEqual(renamed['runtime_id'],old);self.assertIn(old,renamed['aliases'])
        self.assertIn(old,editor.item_ids())
        for payload in [{**original,'_original_id':''},{**renamed,'id':'water','_original_id':'renamed_computer'}]:
            before=(self.game/'content/items.json').read_bytes()
            with self.assertRaises(ValueError):editor.save_item(payload)
            self.assertEqual((self.game/'content/items.json').read_bytes(),before)
        twice=editor.save_item({**renamed,'id':'computer_again','_original_id':'renamed_computer','runtime_id':'forged'})
        self.assertEqual(twice['runtime_id'],old);self.assertIn('renamed_computer',twice['aliases'])

    def test_item_mask_validation(self):
        item=copy.deepcopy(editor.catalog('items','items')[0]);item.update(width=2,height=2,cells=[[0,0],[0,1],[1,1]],texture_binding={'x':-.2,'y':.4,'width':3,'height':1,'rotation':35})
        editor.validate_item(item)
        for cells in [[],[[0,0],[0,0]],[[2,0]],[[0,'bad']]]:
            bad=copy.deepcopy(item);bad['cells']=cells
            with self.assertRaises(ValueError):editor.validate_item(bad)
    def test_furniture_definitions_and_distance_validation(self):
        definitions=editor.catalog('furniture','furniture')
        for definition in definitions:editor.validate_furniture(copy.deepcopy(definition))
        preparation=copy.deepcopy(next(v for v in definitions if v['id']=='preparation'))
        for changes in [{'support_surface':'yes'},{'function_text':3},{'distance_rules':[{'target_type':'furniture','target':'missing','relation':'require','distance':3}]},{'floor_cells':[[99,0]]},{'animation':{'frames':2,'columns':3,'fps':6}},{'storage':{'width':0,'height':6}}]:
            invalid={**preparation,**changes}
            with self.assertRaises(ValueError):editor.validate_furniture(invalid)

    def test_furniture_single_three_state_grid(self):
        furniture=copy.deepcopy(editor.catalog('furniture','furniture')[0])
        furniture.update(width=2,height=2,occupancy_grid=[[1,2],[0,1]],default_placement=None)
        editor.validate_furniture(furniture)
        self.assertNotIn('floor_cells',furniture);self.assertNotIn('wall_cells',furniture)
        for grid in [[[1,3],[0,1]],[[1,True],[0,1]],[[1,2]],[[1],[0,1]],[[0,0],[0,0]]]:
            with self.assertRaises(ValueError):editor.validate_furniture({**furniture,'occupancy_grid':grid})
        legacy=copy.deepcopy(furniture);legacy.pop('occupancy_grid');legacy.update(floor_cells=[[0,0],[1,1]],wall_cells=[[1,0]])
        editor.validate_furniture(legacy)
        self.assertEqual(legacy['occupancy_grid'],[[1,2],[0,1]])
        self.assertNotIn('floor_cells',legacy);self.assertNotIn('wall_cells',legacy)

    def test_customer_item_weights_validation(self):
        customer=self.customer();customer['sell_categories']=['supplies'];customer['sell_item_weights']={'supplies':{'water':5,'ration':0}}
        editor.validate_customer(customer)
        for weights in [{'water':-1},{'unknown_item':3},{'circuit':2},{'water':0}]:
            invalid=copy.deepcopy(customer);invalid['sell_item_weights']['supplies']=weights
            with self.assertRaises(ValueError):editor.validate_customer(invalid)

    def test_customer_quantity_ranges(self):
        customer=self.customer();customer['sell_categories']=['supplies']
        customer['sell_item_counts']={'supplies':{'water':{'min':1,'max':6}}}
        editor.validate_customer(customer)
        for bounds in [{'min':5,'max':2},{'min':-1,'max':2},{'min':1,'max':101},{'min':1.5,'max':3}]:
            invalid=copy.deepcopy(customer);invalid['sell_item_counts']['supplies']['water']=bounds
            with self.assertRaises(ValueError):editor.validate_customer(invalid)

    def test_browser_service_registration_and_link_validation(self):
        original=editor.WEB;previous=dict(editor.SERVICE)
        service=None;thread=None
        try:
            editor.WEB=Path(self.temp.name)/'tools/editors';editor.WEB.mkdir(parents=True)
            connection=self.game/'.godot/metro_browser_connection.json'
            editor.publish_service('http://127.0.0.1:8765','browser',connection)
            manifest=editor.bridge_manifest()
            self.assertEqual(manifest['kind'],'browser')
            self.assertEqual(editor.read(connection)['session_id'],manifest['session_id'])
            self.assertEqual(editor.read(self.game/'content/editor-settings.local.json')['integration'],'browser')
            editor.Handler.token='link-test'
            service=editor.ThreadingHTTPServer(('127.0.0.1',0),editor.Handler)
            thread=threading.Thread(target=service.serve_forever,daemon=True);thread.start()
            url=f'http://127.0.0.1:{service.server_port}'
            def post(path,data,token='link-test'):
                request=urllib.request.Request(url+path,data=json.dumps(data).encode(),headers={'Content-Type':'application/json','X-Editor-Token':token})
                with urllib.request.urlopen(request) as response:return json.load(response)
            payload={'project':str(self.game),'godot_executable':'/local/godot'}
            with self.assertRaises(urllib.error.HTTPError):post('/api/link',payload,'wrong-token')
            with self.assertRaises(urllib.error.HTTPError):post('/api/link',{**payload,'project':str(self.game.parent)})
            result=post('/api/link',{**payload,'editor_root':'/untrusted/injected'})
            self.assertEqual(result['settings']['editor_root'],str(editor.WEB))
            reverse=editor.read(editor.WEB/'.projects.local.json')
            self.assertEqual(next(iter(reverse['projects'].values()))['godot_executable'],'/local/godot')
            post('/api/settings',{'godot_executable':'/updated/godot'})
            self.assertEqual(next(iter(editor.read(editor.WEB/'.projects.local.json')['projects'].values()))['godot_executable'],'/updated/godot')
            editor.atomic(connection,{'session_id':'another-session'})
            editor.unpublish_service(connection);self.assertTrue(connection.exists())
            editor.atomic(connection,manifest)
            editor.unpublish_service(connection);self.assertFalse(connection.exists())
            for invalid in ['http://127.0.0.1:80@other.test','http://127.0.0.1:0','http://127.0.0.1:65536','http://localhost:8765']:
                self.assertFalse(editor.valid_service_url(invalid))
        finally:
            if service:service.shutdown();service.server_close();thread.join()
            editor.WEB=original;editor.SERVICE.clear();editor.SERVICE.update(previous)

    def test_network_roundtrip_conflicts_and_validation(self):
        document=editor.network_document();revision=editor.network_revision()
        document['stations']['编辑测试站']={'position':[300,250],'label':[10,-20]}
        document['lines'].append([99,'aabbcc',['邮电新村',[100,100],'编辑测试站','四平路']])
        document['textures'][0].update(rotation=15,opacity=.5)
        result=editor.save_network(document,revision)
        self.assertNotEqual(result['revision'],revision)
        self.assertEqual(editor.station_map(),document)
        self.assertIn('编辑测试站',editor.read(self.game/'content/stations.json'))
        with self.assertRaises(ValueError):editor.save_network(document,revision)
        for mutate in [lambda d:d['lines'][-1][2].append('不存在站点'),lambda d:d['stations'].pop('邮电新村'),lambda d:d['textures'][0].update(texture='res://../outside.png'),lambda d:d['textures'][0].update(opacity=2),lambda d:d['lines'][-1].__setitem__(2,['邮电新村','邮电新村','四平路']),lambda d:d['textures'][0].update(rotation=float('nan'))]:
            bad=copy.deepcopy(document);mutate(bad)
            with self.assertRaises(ValueError):editor.validate_network(bad)
        self.assertEqual(editor.bridge_manifest()['resources']['network'],'res://content/network_map.json')

    def test_saved_network_is_consumed_by_godot(self):
        godot=os.environ.get('METRO_GODOT')
        if not godot:self.skipTest('METRO_GODOT required')
        # Only this isolated project's data changes; no write to the live Game tree.
        doc=editor.network_document();doc['stations']['编辑测试站']={'position':[120,140],'label':[10,-20]}
        doc['lines']=[[99,'aabbcc',['邮电新村',[100,100],'编辑测试站','四平路']]]
        editor.save_network(doc,editor.network_revision())
        scripts=self.game/'scripts/content';scripts.mkdir(parents=True)
        shutil.copy2(ROOT/'Game/scripts/content/network_catalog.gd',scripts/'network_catalog.gd')
        (self.game/'project.godot').write_text('config_version=5\n[application]\nconfig/name="Network Contract Test"\n',encoding='utf-8')
        test=self.game/'contract.gd';test.write_text('extends SceneTree\nfunc _initialize():\n var map=load("res://scripts/content/network_catalog.gd").read_network()\n assert(map.stations["编辑测试站"][0]==Vector2(120,140))\n assert(map.lines[0][2][1]==Vector2(100,100))\n assert(map.lines[0][2][2]=="编辑测试站")\n print("NETWORK_CONTRACT_OK")\n quit()\n',encoding='utf-8')
        result=subprocess.run([godot,'--headless','--path',str(self.game),'--script',str(test)],capture_output=True,text=True,timeout=20)
        self.assertEqual(result.returncode,0,result.stdout+result.stderr)
        self.assertIn('NETWORK_CONTRACT_OK',result.stdout)
        self.assertNotIn('SCRIPT ERROR',result.stderr)

    def test_active_effect_validation(self):
        item=editor.read(self.game/'content/items.json')['items'][0];item['active_use']={'action':'unknown','amount':25}
        with self.assertRaises(ValueError):editor.validate_item(item)

    def test_authored_content_runs_in_isolated_game(self):
        godot=os.environ.get('METRO_GODOT')
        if not godot:self.skipTest('METRO_GODOT required for runtime integration')
        # Copy source only: never mutate the user's live content or caches.
        shutil.copytree(ROOT/'Game',self.game,dirs_exist_ok=True,ignore=lambda folder,names: {name for name in names if name in {'.godot','__pycache__'} or (Path(folder)==ROOT/'Game' and name in {'runtime','build','saves'})})
        project=self.game/'project.godot'
        config=project.read_text(encoding='utf-8')
        project.write_text(re.sub(r'(?m)^enabled=PackedStringArray\([^\n]*\)$','enabled=PackedStringArray()',config),encoding='utf-8')
        data=editor.read(self.game/'content/customers.json')
        for customer in data['customers']:customer['weight']=0
        editor.atomic(self.game/'content/customers.json',data)
        custom=copy.deepcopy(editor.catalog('items','items')[0]);custom.update(cells=[[0,0],[1,0]],texture_binding={'x':-.1,'y':0,'width':1.7,'height':.9,'rotation':25},id='editor_part',name='编辑零件',texture='res://assets/textures/temp/items/scrap_metal.png',price=17.25,width=2,height=1,category='materials',rarity=1)
        editor.validate_item(custom);editor.upsert_catalog('items','items',custom)
        storage={**custom,'id':'editor_storage','name':'编辑储物箱','tags':['storage'],'storage':{'width':7,'height':6}}
        editor.save_item(storage)
        water=next(i for i in editor.catalog('items','items') if i['id']=='water')
        editor.save_item({**water,'id':'drinking_water','_original_id':'water'})
        editor.save_customer(self.customer())
        output=Path(os.environ['METRO_TEST_RESULTS'])
        env=os.environ.copy()
        for name,folder in [('XDG_CONFIG_HOME','config'),('XDG_DATA_HOME','data'),('XDG_CACHE_HOME','cache')]:
            path=Path(self.temp.name)/folder;path.mkdir(exist_ok=True);env[name]=str(path)
        command=[godot,'--headless','--path',str(self.game)]
        imported=subprocess.run(command+['--editor','--import'],env=env,capture_output=True,encoding='utf-8',errors='replace',timeout=100)
        (output/'editor_content_import.log').write_text(imported.stdout+imported.stderr,encoding='utf-8')
        self.assertEqual(imported.returncode,0,imported.stdout+imported.stderr)
        self.assertNotIn('SCRIPT ERROR:',imported.stdout+imported.stderr)
        with patch.object(editor,'godot_executable',return_value=godot):
            scene=editor.street_scene('邮电新村')
            def node(state,path): return next(node for node in state['nodes'] if node['path']==path)
            self.assertEqual(node(scene,'Middle/地库/Middle/维修铺储物柜')['kind'],'CABINET')
            art='Middle/建筑1/Exterior/外立面'
            self.assertTrue(node(scene,art)['fields']['texture'].endswith('building_outside.png'))
            cabinet='Middle/建筑1/Interior/服务站储物柜'
            landing='Middle/地铁站/Arrival'
            change=[
                dict(op='set',path=landing,field='position',value=[76,0]),
                dict(op='set',path=cabinet,field='loot_weights',value={'book':9}),
                dict(op='set',path=cabinet+'/Interaction/Shape',field='shape_size',value=[168,110]),
                dict(op='add',path='Middle',piece='npc',position=[2060,874]),
            ]
            updated=editor.street_scene('邮电新村',change,scene['revision'])
            self.assertNotEqual(updated['revision'],scene['revision'])
            with self.assertRaisesRegex(ValueError,'其他编辑器'):
                editor.street_scene('邮电新村',change,scene['revision'])
            reopened=editor.street_scene('邮电新村')
            self.assertEqual(node(reopened,landing)['fields']['position'],[76,0])
            self.assertEqual(node(reopened,cabinet+'/Interaction/Shape')['fields']['shape_size'],[168,110])
            self.assertEqual(node(reopened,'Middle/建筑1/Interior/宿舍储物柜/Interaction/Shape')['fields']['shape_size'],[108,110])
            self.assertEqual(node(reopened,art)['fields']['texture'],node(scene,art)['fields']['texture'])
            npc=node(reopened,'Middle/剧情NPC')
            self.assertEqual(npc['fields']['position'],[2060,874])
            updated=editor.street_scene('邮电新村',[dict(op='set',path=npc['path'],field='customer_id',value='editor_test')],reopened['revision'])
            self.assertEqual(node(editor.street_scene('邮电新村'),npc['path'])['fields']['customer_id'],'editor_test')
            with self.assertRaises(ValueError):
                editor.street_scene('邮电新村',[dict(op='set',path=cabinet+'/Interaction/Shape',field='shape_size',value=[-5,110])],updated['revision'])
            self.assertEqual(editor.street_scene('邮电新村')['revision'],updated['revision'])
        for name,args in [('editor_level_preview' ,['--script','res://scripts/content/preview_level.gd','--quit-after','3','--','--preview-station=邮电新村']),('editor_content_runtime',['--script',str(ROOT/'test/cases/test_content_runtime.gd'),'--','--save-file='+str(output/'editor_runtime_home.json')])]:
            result=subprocess.run([godot,'--headless','--path',str(self.game)]+args,env=env,capture_output=True,encoding='utf-8',errors='replace',timeout=100)
            log=result.stdout+result.stderr;(output/(name+'.log')).write_text(log,encoding='utf-8')
            self.assertEqual(result.returncode,0,log);self.assertNotIn('SCRIPT ERROR:',log);self.assertNotIn('ERROR:',log)
            if name.endswith('runtime'):self.assertIn('CONTENT_RUNTIME_OK',log)

if __name__=='__main__':unittest.main()
