'use strict';

const StreetEditor={document:null,changes:[],selected:'.',view:null,drag:null,expanded:new Set(['objects'])};
const streetCanvas=$('streetCanvas');
const streetKinds={building:'建筑',cabinet:'储物柜',enemy:'怪物',pickup:'地面物资',npc:'NPC',vehicle:'车辆',obstacle:'障碍物',lamp:'路灯'};
const streetFields={
 position:'位置',scale:'缩放',rotation_degrees:'旋转角度',visible:'可见',z_index:'绘制层级',
 texture:'贴图路径',centered:'贴图居中',offset:'贴图偏移',flip_h:'水平镜像',flip_v:'垂直镜像',
 shape_size:'矩形尺寸',disabled:'停用判定',curve_points:'路径顶点（位置、入切线、出切线）',
 title:'名称',link_prompt:'E 键交互提示（留空自动生成）',station_message:'撤离说明',station_picture:'撤离插图',loot_rolls:'掉落次数',
 spawn_chance:'掉落概率（0–1）',loot_weights:'物品 ID 与权重',item_kind:'固定物品 ID',
 enemy_id:'怪物',initial_facing:'初始朝向（−1 左 / 1 右）',character_id:'剧情角色',
 display_name:'街道名称',walk_range:'步行范围',floor_y:'地面 Y',daylight:'日间光照',
 view_width:'镜头宽度',camera_limits:'镜头边界',camera_center_y:'镜头中心 Y',camera_dead_zone:'镜头死区',
 camera_response:'镜头响应',rear_scroll:'背景滚动倍率',middle_scroll:'中景滚动倍率',front_scroll:'前景滚动倍率',
 rear_offset:'背景偏移',middle_offset:'中景偏移',front_offset:'前景偏移',
 interior_walk:'室内步行范围',room_light:'室内照明',
};

function streetStations(){
 const list=$('stations');
 list.replaceChildren();
 for(const station of Object.keys(S.project.native_streets||{}))option(list,station,station.startsWith('res://')?'支路 · '+station.split('/').at(-1):station);
 if(![...list.options].some(entry=>entry.value===S.station))S.station=list.options[0]?.value||'';
 list.value=S.station;
}
async function readStreet(station=S.station){
 if(!station)throw Error('工程中暂无已登记的正式街景。');
 const data=await api('/api/street?station='+encodeURIComponent(station));
 S.station=station;
 $('stations').value=station;
 loadStreet(data);
 status('已读取 '+station+' 的游戏场景。');
}
function loadStreet(data,keepSelection=false){
 StreetEditor.saved=clone(data);
 StreetEditor.document=data;
 StreetEditor.changes=[];
 if(!keepSelection||!data.nodes.some(node=>node.path===StreetEditor.selected))StreetEditor.selected='.';
 $('streetPath').textContent=data.scene;
 $('streetPlay').disabled=S.station.startsWith('res://');
 $('streetPiece').replaceChildren();
 for(const piece of data.palette)option($('streetPiece'),piece,streetKinds[piece]);
 renderStreetTree();
 renderStreetFields();
 if(keepSelection)renderStreet();else resetStreetView();
}
function selectedStreetNode(){return StreetEditor.document?.nodes.find(node=>node.path===StreetEditor.selected)}
function streetDeleted(path){return StreetEditor.changes.some(change=>change.op==='delete'&&(path===change.path||path.startsWith(change.path+'/')))}
function streetNodeName(node){return node.title&&node.title!==node.name?node.name+' · '+node.title:node.name}
const streetSections={objects:'物件与容器',art:'美术层',physics:'碰撞与交互层',markers:'落点与掉落路径'};
function streetNodeSection(node){
 if(['Sprite2D','Polygon2D'].includes(node.type))return 'art';
 if(['Area2D','StaticBody2D','CollisionShape2D','CollisionPolygon2D'].includes(node.type))return 'physics';
 if(['Marker2D','Path2D'].includes(node.type))return 'markers';
 return 'objects';
}
function streetNodeZone(node,nodes){
 let parent=nodes.get(node.parent);
 while(parent&&parent.path!=='.'){
  if(parent.fields.walk_range||['Interior','Exterior'].includes(parent.name))return parent.path;
  parent=nodes.get(parent.parent);
 }
 return node.path.split('/')[0];
}
function streetFolder(key,title,searching){
 const group=document.createElement('details');
 const caption=document.createElement('summary');
 caption.textContent=title;
 group.append(caption);
 group.open=searching||StreetEditor.expanded.has(key);
 group.ontoggle=()=>{
  if(!group.isConnected||searching)return;
  if(group.open)StreetEditor.expanded.add(key);else StreetEditor.expanded.delete(key);
 };
 return group;
}
function renderStreetTree(reveal=false){
 const list=$('streetTree'),query=$('streetSearch').value.trim().toLowerCase();
 const source=StreetEditor.document?.nodes||[];
 const nodes=new Map(source.map(node=>[node.path,node]));
 const sections=new Map(),zones=new Map();
 const fragment=document.createDocumentFragment();
 for(const node of source){
  if(streetDeleted(node.path)||(query&&![node.path,node.title,node.kind].join(' ').toLowerCase().includes(query)))continue;
  const selected=node.path===StreetEditor.selected;
  const section=streetNodeSection(node);
  const label=section==='objects'||!node.parent?streetNodeName(node):node.parent.split('/').at(-1)+' / '+node.name;
  const row=button(label,()=>selectStreetNode(node.path),selected?'selected':'');
  row.dataset.sceneNode=node.path;
  row.title=node.path;
  if(node.path==='.'){fragment.append(row);continue}
  if(!sections.has(section))sections.set(section,streetFolder(section,streetSections[section],Boolean(query)));
  const zone=streetNodeZone(node,nodes),key=section+'/'+zone;
  const zoneLabel={Rear:'远景',Middle:'街道',Front:'前景',Interior:'室内',Exterior:'外立面'};
  if(!zones.has(key)){
   const name=zone.split('/').map(part=>zoneLabel[part]||part).join(' / ');
   const folder=streetFolder(key,name,Boolean(query));
   sections.get(section).append(folder);
   zones.set(key,folder);
  }
  const folder=zones.get(key);
  folder.append(row);
  if(selected&&reveal){sections.get(section).open=true;folder.open=true}
 }
 for(const key of Object.keys(streetSections))if(sections.has(key))fragment.append(sections.get(key));
 list.replaceChildren(fragment);
}
function selectStreetNode(path){
 StreetEditor.selected=path;
 renderStreetTree(true);
 renderStreetFields();
 renderStreet();
}
function setStreetField(node,field,value){
 node.fields[field]=value;
 StreetEditor.changes=StreetEditor.changes.filter(change=>!(change.op==='set'&&change.path===node.path&&change.field===field));
 if(JSON.stringify(node.original[field])!==JSON.stringify(value))StreetEditor.changes.push({op:'set',path:node.path,field,value});
 renderStreet();
 dirty();
}
function renderStreetFields(){
 const node=selectedStreetNode(),form=$('streetInspector');
 form.replaceChildren();
 $('streetAdd').disabled=!node?.can_add;
 $('streetRemove').disabled=!node?.can_delete;
 if(!node)return;
 const heading=document.createElement('h3');heading.textContent=streetNodeName(node);form.append(heading);
 const path=document.createElement('p');path.className='street-node-path';path.textContent=node.path+(node.stable_id?' · '+node.stable_id:'');form.append(path);
 if(node.kind){
  const shortcuts=document.createElement('div');
  for(const [label,relative] of [['贴图','Art'],['立面','Exterior/外立面'],['剖面','Interior/内侧'],['碰撞','Body/Shape'],['交互','Interaction/Shape'],['命中','Hitbox/Shape'],['落点','Arrival'],['掉落路径','DropPath']]){
   const child=node.path+'/'+relative;
   if(StreetEditor.document.nodes.some(entry=>entry.path===child))shortcuts.append(button(label,()=>selectStreetNode(child)));
  }
  if(shortcuts.childElementCount)form.append(shortcuts);
 }
 node.original??=clone(node.fields);
 for(const [key,value] of Object.entries(node.fields)){
  const label=document.createElement('label');
  label.textContent=streetFields[key]||key;
  let input;
  if(['enemy_id','character_id','item_kind'].includes(key)){
   input=document.createElement('select');
   const entries=key==='enemy_id'?S.project.enemies:key==='character_id'?Object.entries(S.project.characters||{}).filter(([id])=>id!=='narrator').map(([id,role])=>({id,name:role.name})):S.project.items;
   for(const entry of entries.filter(entry=>!entry.deleted))option(input,entry.id,entry.name);
   if(![...input.options].some(entry=>entry.value===value))option(input,value,value);
   input.value=value;
  }else if(typeof value==='boolean'){
   input=document.createElement('input');input.type='checkbox';input.checked=value;
  }else if(['loot_weights','curve_points','station_message'].includes(key)){
   input=document.createElement('textarea');input.rows=key==='station_message'?2:4;
   input.value=key==='station_message'?value:JSON.stringify(value);
  }else{
   input=document.createElement('input');input.type=typeof value==='number'?'number':'text';
   if(input.type==='number')input.step='any';
   input.value=Array.isArray(value)?value.join(', '):value??'';
  }
  input.dataset.streetField=key;
  input.onchange=()=>{
   try{
    let next=input.type==='checkbox'?input.checked:input.type==='number'?input.valueAsNumber:input.value;
    if(key==='loot_weights'||key==='curve_points')next=JSON.parse(next);
    else if(Array.isArray(value)){
     const parts=next.split(/[,，]/).map(text=>text.trim());
     if(parts.length!==2||parts.some(part=>part===''||!Number.isFinite(Number(part))))throw Error('请输入两个逗号分隔的数字。');
     next=parts.map(Number);
    }else if(typeof next==='number'&&!Number.isFinite(next))throw Error('请输入有效数字。');
    setStreetField(node,key,next);
    input.removeAttribute('aria-invalid');
   }catch(error){input.setAttribute('aria-invalid','true');status(error.message,true)}
  };
  label.append(input);
  form.append(label);
 }
}

function sceneTransform(fields){
 const [x,y]=fields.position,[sx,sy]=fields.scale;
 return new DOMMatrix().translate(x,y).rotate(fields.rotation_degrees).scale(sx,sy);
}
function streetArt(node,transform){
 const [x,y,w,h]=node.art.rect,[iw,ih]=node.art.texture_size,[columns,rows]=node.art.frames;
 const old=node.original||node.fields,[ox,oy]=old.offset,[nx,ny]=node.fields.offset;
 const left=x+nx-ox+(old.centered!==node.fields.centered?(node.fields.centered?-w/2:w/2):0);
 const top=y+ny-oy+(old.centered!==node.fields.centered?(node.fields.centered?-h/2:h/2):0);
 const frameWidth=iw/columns,frameHeight=ih/rows;
 const viewport=[node.art.frame%columns*frameWidth,Math.floor(node.art.frame/columns)*frameHeight,frameWidth,frameHeight];
 const tile=svgElement('svg',{x:left,y:top,width:w,height:h,viewBox:viewport.join(' '),preserveAspectRatio:'none',overflow:'hidden'});
 tile.append(svgElement('image',{href:'/asset?path='+encodeURIComponent(node.fields.texture),width:iw,height:ih}));
 const cx=left+w/2,cy=top+h/2;
 const flip=' translate('+cx+' '+cy+') scale('+(node.fields.flip_h?-1:1)+' '+(node.fields.flip_v?-1:1)+') translate('+(-cx)+' '+(-cy)+')';
 const group=svgElement('g',{transform:transform+flip,'data-node':node.path});
 group.append(tile);return group;
}
function renderStreet(){
 const data=StreetEditor.document;if(!data)return;
 const view=StreetEditor.view||[0,0,4400,1700],states=new Map(),graphics=[],guides=[];
 streetCanvas.setAttribute('viewBox',view.join(' '));
 for(const node of data.nodes){
  const parent=states.get(node.parent);
  const matrix=(parent?.matrix||new DOMMatrix()).multiply(sceneTransform(node.fields));
  const z=(parent?.z||0)+node.fields.z_index;
  const cutaway=$('streetInterior').checked;
  const visible=(parent?.visible??true)&&!streetDeleted(node.path)&&(node.name==='Interior'?cutaway:node.name==='Exterior'?!cutaway:node.fields.visible);
  states.set(node.path,{matrix,z,visible});
  if(!visible)continue;
  const transform='matrix('+[matrix.a,matrix.b,matrix.c,matrix.d,matrix.e,matrix.f].join(' ')+')';
  if($('streetArt').checked&&node.polygon)graphics.push({z,element:svgElement('polygon',{points:node.polygon.map(p=>p.join(',')).join(' '),fill:node.color,transform,'pointer-events':'none'})});
  if($('streetArt').checked&&node.art&&node.fields.texture)graphics.push({z,element:streetArt(node,transform)});
  if($('streetShapes').checked||node.path===StreetEditor.selected){
   if(node.bounds&&!node.fields.disabled){
    const [bx,by,bw,bh]=node.bounds,[w,h]=node.fields.shape_size||[bw,bh],x=bx+(bw-w)/2,y=by+(bh-h)/2;
    guides.push(svgElement('rect',{x,y,width:w,height:h,transform,'data-node':node.path,class:'street-hit '+(node.path===StreetEditor.selected?'street-chosen':'')}));
   }
  }
  if($('streetMarkers').checked||node.path===StreetEditor.selected){
   if(node.curve)guides.push(svgElement('polyline',{points:node.curve.map(p=>p.join(',')).join(' '),transform,'data-node':node.path,class:'street-curve'}));
   if(node.kind||node.type==='Marker2D'||node.path===StreetEditor.selected)guides.push(svgElement('circle',{cx:matrix.e,cy:matrix.f,r:view[2]*0.005,'data-node':node.path,class:node.path===StreetEditor.selected?'street-chosen':'street-marker'}));
  }
 }
 StreetEditor.matrices=states;
 streetCanvas.replaceChildren(...graphics.sort((a,b)=>a.z-b.z).map(entry=>entry.element),...guides);
}
function resetStreetView(){
 const f=StreetEditor.document?.nodes[0].fields;if(!f)return;
 StreetEditor.view=[f.camera_limits[0]-100,f.camera_center_y-f.view_width*0.42,f.camera_limits[1]-f.camera_limits[0]+200,Math.max(1250,f.floor_y+680)];
 renderStreet();
}
function streetPoint(event){return new DOMPoint(event.clientX,event.clientY).matrixTransform(streetCanvas.getScreenCTM().inverse())}
streetCanvas.addEventListener('wheel',event=>{
 if(!StreetEditor.view)return;
 event.preventDefault();
 const point=streetPoint(event),[x,y,w,h]=StreetEditor.view,ratio=event.deltaY<0?0.85:1.18;
 if(w*ratio<200||w*ratio>18000)return;
 StreetEditor.view=[point.x+(x-point.x)*ratio,point.y+(y-point.y)*ratio,w*ratio,h*ratio];renderStreet();
},{passive:false});
streetCanvas.oncontextmenu=event=>event.preventDefault();
streetCanvas.onpointerdown=event=>{
 if(!StreetEditor.document)return;
 if(event.button===1||event.button===2){
  StreetEditor.drag={pan:streetPoint(event)};
 }else if(event.button===0){
  const path=event.target.closest('[data-node]')?.dataset.node;if(!path)return;
  selectStreetNode(path);
  const node=selectedStreetNode(),inverse=(StreetEditor.matrices.get(node.parent)?.matrix||new DOMMatrix()).inverse();
  StreetEditor.drag={node,inverse,start:streetPoint(event).matrixTransform(inverse),position:[...node.fields.position]};
 }else return;
 streetCanvas.setPointerCapture(event.pointerId);
};
streetCanvas.onpointermove=event=>{
 const drag=StreetEditor.drag;if(!drag)return;
 const point=streetPoint(event);
 if(drag.pan){
  StreetEditor.view[0]+=drag.pan.x-point.x;StreetEditor.view[1]+=drag.pan.y-point.y;renderStreet();
 }else if(drag.node){
  const at=point.matrixTransform(drag.inverse);
  if(Math.hypot(at.x-drag.start.x,at.y-drag.start.y)>0.5||drag.moved){
   drag.moved=true;
   setStreetField(drag.node,'position',[drag.position[0]+at.x-drag.start.x,drag.position[1]+at.y-drag.start.y].map(value=>Math.round(value*10)/10));
  }
 }
};
streetCanvas.onpointerup=streetCanvas.onpointercancel=()=>{
 if(StreetEditor.drag?.moved)renderStreetFields();StreetEditor.drag=null;
};
for(const id of ['streetInterior','streetArt','streetShapes','streetMarkers'])$(id).onchange=renderStreet;
$('streetSearch').oninput=()=>renderStreetTree();
$('streetFit').onclick=resetStreetView;
$('streetAdd').onclick=run(()=>{
 const node=selectedStreetNode();if(!node?.can_add)return;
 const floor=node.name==='Interior'?0:StreetEditor.document.nodes.find(entry=>entry.path===node.parent)?.fields.floor_y;
 const position=[$('streetAddX').valueAsNumber,$('streetAddY').value===''?floor:$('streetAddY').valueAsNumber];
 if(position.some(value=>!Number.isFinite(value)))throw Error('请输入有效的放置坐标。');
 StreetEditor.changes.push({op:'add',path:node.path,piece:$('streetPiece').value,position});
 status('已安排添加，保存后显示新节点。');dirty();
});
$('streetRemove').onclick=run(()=>{
 const node=selectedStreetNode();if(!node?.can_delete)return;
 StreetEditor.changes.push({op:'delete',path:node.path});selectStreetNode(node.parent);dirty();
});
$('streetGodot').onclick=run(()=>openStreetAction('street-editor'));
$('streetPlay').onclick=run(()=>openStreetAction('preview'));
async function openStreetAction(action){
 if(EditSession.hasChanges()&&!await EditSession.ask())return;
 await api('/api/godot',{action,station:S.station});
 status(action==='preview'?'正在试玩 '+S.station:'正在 Godot 打开 '+S.station);
}

const streetGraphDialog=document.createElement('dialog');
streetGraphDialog.id='streetGraphDialog';
streetGraphDialog.innerHTML='<h2>关卡与站点连接</h2><div class="bar"><label>新关卡站点<select id="graphNewStation"></select></label><button id="graphCreate">新增关卡</button></div><div class="bar"><label>连接本站<select id="graphOtherStation"></select></label><button id="graphConnect">生成双向连接</button></div><p id="graphMessage" role="status"></p><div id="graphConnections"></div><button id="graphClose">关闭</button>';
document.body.append(streetGraphDialog);
let streetGraphData;

function renderStreetGraph(data){
 streetGraphData=data;
 S.project.native_streets=data.stations;
 streetStations();
 const fresh=$('graphNewStation'),other=$('graphOtherStation');
 fresh.replaceChildren();other.replaceChildren();
 for(const station of S.project.stations){
  if(!Object.hasOwn(data.stations,station))option(fresh,station,station);
  else if(station!==S.station)option(other,station,station);
 }
 $('graphCreate').disabled=!fresh.options.length;
 $('graphConnect').disabled=!other.options.length||!S.station;
 const list=$('graphConnections');list.replaceChildren();
 for(const connection of data.connections.filter(entry=>entry.ends.some(end=>end.station===S.station))){
  const section=document.createElement('fieldset'),title=document.createElement('legend');
  title.textContent=connection.ends.map(end=>end.station).join(' ↔ ');
  section.append(title);
  if(connection.ends.length!==2){section.append('连接不完整，请在 Godot 检查这条连接。');list.append(section);continue}
  const fields=[];
  for(const endpoint of connection.ends){
   const x=document.createElement('input'),prompt=document.createElement('input');
   x.type='number';x.step='any';x.value=endpoint.x;prompt.value=endpoint.prompt;prompt.maxLength=200;prompt.placeholder='前往目标站';
   for(const [title,input] of [[endpoint.station+' · 箭头 X',x],[endpoint.station+' · 交互提示',prompt]]){
    const label=document.createElement('label');
    label.textContent=title;label.append(input);section.append(label);
   }
   fields.push([endpoint.station,x,prompt]);
  }
  section.append(button('保存两端',()=>graphChange({action:'edit',id:connection.id,ends:Object.fromEntries(fields.map(([station,x,prompt])=>[station,{x:x.valueAsNumber,prompt:prompt.value}]))})));
  section.append(button('移除双向连接',async()=>{
   if(confirm('移除两站之间的这条步行连接？'))await graphChange({action:'remove',id:connection.id});
  }));
  list.append(section);
 }
}

async function graphChange(request){
 for(const control of streetGraphDialog.querySelectorAll('button'))control.disabled=true;
 const message=$('graphMessage');
 message.textContent='正在保存…';
 try{
  const result=await api('/api/street-graph',{...request,revision:streetGraphData.revision});
  S.project.native_streets=result.stations;
  await readStreet(request.action==='create'?request.station:S.station);
  EditSession.enter('level/'+S.station);
  message.textContent='已保存。';
 }catch(error){message.textContent=error.message}
 finally{
  $('graphClose').disabled=false;
  try{renderStreetGraph(await api('/api/street-graph'))}
  catch(error){message.textContent=error.message}
 }
}
$('streetGraph').onclick=run(async()=>{
 if(EditSession.hasChanges()&&!await EditSession.ask())return;
 $('graphMessage').textContent='';
 renderStreetGraph(await api('/api/street-graph'));
 streetGraphDialog.showModal();
});
$('graphCreate').onclick=run(()=>graphChange({action:'create',station:$('graphNewStation').value,near:S.station}));
$('graphConnect').onclick=run(()=>graphChange({action:'connect',from:S.station,to:$('graphOtherStation').value}));
$('graphClose').onclick=()=>streetGraphDialog.close();
