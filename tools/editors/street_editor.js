'use strict';

const StreetEditor={document:null,changes:[],selected:'.',view:null,drag:null,expanded:new Set(['objects'])};
const streetCanvas=$('streetCanvas');
const streetKinds={building:'建筑',cabinet:'储物柜',enemy:'怪物',pickup:'地面物资',npc:'NPC',vehicle:'车辆',story_zone:'对话触发区',special_pickup:'特殊物资刷新点',obstacle:'障碍物',lamp:'路灯'};
const zoneOptions={refresh_policy:['原有规则','每日','每次出发','一次性'],once_condition:['拾取成功','成功回收','任务完成'],trigger_mode:['走近','按 E 交互','拾取成功'],frequency:['沿用剧情','仅一次','每天一次','每次'],presentation:['沿用剧情','随行字幕','立绘']};
const streetFields={
 trigger_mode:'触发方式',frequency:'触发频率',presentation:'演出方式',dialogue_id:'对白节点',event_name:'事件名（未指定节点时）',
 interaction_caption:'E 键提示',radius:'触发半径',resident_only:'需要钼钼入住',required_flag:'前置标记（如 done/F01）',required_item:'随身携带',pickup_kind:'拾取物品',
 special_loot:'按辐射抽取特殊物资',red_low:'低辐射红色概率（%）',red_medium:'中辐射红色概率（%）',red_high:'高辐射红色概率（%）',red_weights:'红色物品 ID 与权重',
 position:'位置',scale:'缩放',rotation_degrees:'旋转角度',visible:'可见',z_index:'绘制层级',
 texture:'贴图路径',centered:'贴图居中',offset:'贴图偏移',flip_h:'水平镜像',flip_v:'垂直镜像',
 shape_size:'矩形尺寸',disabled:'停用判定',curve_points:'路径顶点（位置、入切线、出切线）',
 title:'名称',link_prompt:'E 键交互提示（留空自动生成）',station_message:'撤离说明',station_picture:'撤离插图',loot_rolls:'掉落次数',
 refresh_policy:'刷新周期',once_condition:'一次性完成条件',completion_flag:'完成标记（不含 plot/）',stable_id:'稳定编号（留空后保存自动生成）',
 spawn_chance:'掉落概率（0–1）',loot_weights:'物品 ID 与权重',item_kind:'固定物品 ID',
 enemy_id:'怪物',initial_facing:'初始朝向（−1 左 / 1 右）',character_id:'剧情角色',
 display_name:'街道名称',walk_range:'步行范围',floor_y:'地面 Y',daylight:'日间光照',
 view_width:'镜头宽度',camera_limits:'镜头边界',camera_center_y:'镜头中心 Y',camera_dead_zone:'镜头死区',
 camera_response:'镜头响应',rear_scroll:'背景滚动倍率',middle_scroll:'中景滚动倍率',front_scroll:'前景滚动倍率',
 rear_offset:'背景偏移',middle_offset:'中景偏移',front_offset:'前景偏移',
 interior_walk:'室内步行范围',room_light:'室内照明',
 street_saturation:'街景饱和度（0–1）',
};

function streetLabel(station=S.station){
 return station.startsWith('res://')?'街区 · '+(S.project.street_labels?.[station]||station.split('/').at(-1)):station;
}
function streetStations(){
 const list=$('stations');
 list.replaceChildren();
 for(const station of Object.keys(S.project.native_streets||{}))option(list,station,streetLabel(station));
 if(![...list.options].some(entry=>entry.value===S.station))S.station=list.options[0]?.value||'';
 list.value=S.station;
}
async function readStreet(station=S.station){
 if(!station)throw Error('工程中暂无已登记的正式街景。');
 const data=await api('/api/street?station='+encodeURIComponent(station));
 S.station=station;
 $('stations').value=station;
 loadStreet(data);
 status('已读取 '+streetLabel(station)+' 的游戏场景。');
}
function loadStreet(data,keepSelection=false){
 cancelPickupDrag();
 StreetEditor.saved=clone(data);
 StreetEditor.document=data;
 StreetEditor.changes=[];
 if(!keepSelection||!data.nodes.some(node=>node.path===StreetEditor.selected))StreetEditor.selected='.';
 $('streetPath').textContent=data.scene;
 const label=data.nodes.find(node=>node.path==='.')?.fields.display_name;
 if(S.station.startsWith('res://')&&label&&S.project.street_labels?.[S.station]!==label){
  S.project.street_labels??={};
  S.project.street_labels[S.station]=label;streetStations();
 }
 $('streetPlay').textContent=S.station.startsWith('res://')?'试玩本街区':'试玩本站';
 $('streetPiece').replaceChildren();
 for(const piece of data.palette)option($('streetPiece'),piece,streetKinds[piece]);
 renderStreetTree();
 renderStreetFields();
 if(keepSelection)renderStreet();else resetStreetView();
}
function selectedStreetNode(){return StreetEditor.document?.nodes.find(node=>node.path===StreetEditor.selected)}
// Field values are independent of the last save. Never copy artwork or camera state into history.
function streetDraft(){
 return {
  fields:Object.fromEntries(StreetEditor.document.nodes.filter(node=>!node.pending).map(node=>[node.path,node.fields])),
  pieces:StreetEditor.changes.filter(change=>change.op!=='set'),
 };
}
function restoreStreetDraft(draft,selected){
 // Recompute the pending patch against the latest Godot revision, even after Ctrl+S.
 StreetEditor.document=clone(StreetEditor.saved);
 StreetEditor.changes=[];
 for(const node of StreetEditor.document.nodes){
  const fields=draft.fields[node.path];
  for(const [field,value] of Object.entries(fields)){
   if(JSON.stringify(node.fields[field])===JSON.stringify(value))continue;
   node.original??=clone(node.fields);
   node.fields[field]=value;
   StreetEditor.changes.push({op:'set',path:node.path,field,value});
  }
 }
 StreetEditor.changes.push(...draft.pieces);
 for(const change of draft.pieces)if(change.op==='add'&&change.fields)appendPlacementNode(change);
 selectStreetNode(streetDeleted(selected)?'.':selected);
}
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
 // Pending placements share their fields with the add operation. Their path doesn't exist on disk yet.
 if(!node.pending){
  StreetEditor.changes=StreetEditor.changes.filter(change=>!(change.op==='set'&&change.path===node.path&&change.field===field));
  if(JSON.stringify(node.original[field])!==JSON.stringify(value))StreetEditor.changes.push({op:'set',path:node.path,field,value});
 }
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
  if(['PICKUP','CABINET'].includes(node.kind)&&node.can_delete&&StreetEditor.document.nodes.some(n=>n.path===node.parent&&n.can_add)&&!node.story_pickup)
   shortcuts.append(button('复制点位',()=>duplicateLoot(node)));
  if(shortcuts.childElementCount)form.append(shortcuts);
 }
 node.original??=clone(node.fields);
 for(const [key,value] of Object.entries(node.fields)){
  if(key==='once_condition'&&node.fields.refresh_policy!==3)continue;
  if(key==='completion_flag'&&(node.fields.refresh_policy!==3||node.fields.once_condition!==2))continue;
  if(key==='vehicle_parts'){
   for(const [id,title] of Object.entries({bolts:'螺丝',tire:'轮胎',steel_plate:'钢板',car_battery:'汽车电池',engine:'引擎'})){
    const row=document.createElement('label'),field=document.createElement('input');
    row.textContent=title+'数量';field.type='number';field.min=0;field.max=100000;field.step=1;
    field.value=value[id]??0;field.required=true;field.dataset.streetField='vehicle_parts.'+id;
    field.onchange=()=>{if(field.reportValidity())setStreetField(node,key,{...node.fields[key],[id]:field.valueAsNumber})};
    row.append(field);form.append(row);
   }
   continue;
  }
  if(node.kind==='PICKUP'&&!node.fields.special_loot&&['red_low','red_medium','red_high','red_weights','loot_weights'].includes(key))continue;
  if(key==='pickup_kind'&&node.fields.trigger_mode!==2||key==='interaction_caption'&&node.fields.trigger_mode!==1)continue;
  const label=document.createElement('label');
  label.textContent=streetFields[key]||key;
  let input;
  if(zoneOptions[key]||['dialogue_id','required_item','pickup_kind'].includes(key)){
   input=document.createElement('select');
   if(zoneOptions[key])zoneOptions[key].forEach((name,n)=>option(input,String(n),name));
   else if(key==='dialogue_id'){
    option(input,'','按事件名匹配');
    for(const [id,title] of Object.entries(StreetEditor.document.dialogues||{}))option(input,id,id+' · '+title);
   }else{
    option(input,'',key==='pickup_kind'?'任意物品':'不限');
    for(const item of streetChoices('item_kind'))option(input,pickupId(item),pickupLabel(item));
   }
   if(![...input.options].some(o=>o.value===String(value)))option(input,String(value),String(value));
   input.value=String(value);
  }else if(['enemy_id','character_id','item_kind'].includes(key)){
   input=document.createElement('select');
   for(const entry of streetChoices(key)){
    if(key==='item_kind')option(input,pickupId(entry),pickupLabel(entry));
    else option(input,entry.id,entry.name);
   }
   if(![...input.options].some(entry=>entry.value===value))option(input,value,value);
   input.value=value;
  }else if(typeof value==='boolean'){
   input=document.createElement('input');input.type='checkbox';input.checked=value;
  }else if(['loot_weights','red_weights','curve_points','station_message'].includes(key)){
   input=document.createElement('textarea');input.rows=key==='station_message'?2:4;
   input.value=key==='station_message'?value:JSON.stringify(value);
  }else{
   input=document.createElement('input');input.type=typeof value==='number'?'number':'text';
   if(input.type==='number')input.step='any';
   if(key==='street_saturation'||key==='spawn_chance'){input.min=0;input.max=1;input.step=0.01}
   input.value=Array.isArray(value)?value.join(', '):value??'';
  }
  input.dataset.streetField=key;
  input.onchange=()=>{
   try{
    let next=input.type==='checkbox'?input.checked:input.type==='number'?input.valueAsNumber:input.value;
    if(zoneOptions[key])next=Number(input.value);
    else if(['loot_weights','red_weights','curve_points'].includes(key))next=JSON.parse(next);
    else if(Array.isArray(value)){
     const parts=next.split(/[,，]/).map(text=>text.trim());
     if(parts.length!==2||parts.some(part=>part===''||!Number.isFinite(Number(part))))throw Error('请输入两个逗号分隔的数字。');
     next=parts.map(Number);
    }else if(typeof next==='number'&&!Number.isFinite(next))throw Error('请输入有效数字。');
    if(key==='spawn_chance'&&(next<0||next>1||!input.checkValidity()))throw Error('掉落概率须在 0 到 1 之间，步进 0.01。');
    if(key==='street_saturation'&&(next<0||next>1))throw Error('街景饱和度须在 0 到 1 之间。');
    setStreetField(node,key,next);
    if(['trigger_mode','special_loot','refresh_policy','once_condition'].includes(key))renderStreetFields();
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
 const image=svgElement('image',{href:'/asset?path='+encodeURIComponent(node.fields.texture),width:iw,height:ih});
 image.addEventListener('error',()=>{
  if(!image.isConnected)return;
  image.remove();
  const missing=svgElement('rect',{x:0,y:0,width:iw,height:ih,fill:'#993b3818',stroke:'#ba3d33','stroke-width':2,'vector-effect':'non-scaling-stroke'});
  const title=svgElement('title');
  title.textContent='无法加载贴图 '+node.fields.texture;
  missing.append(title);tile.append(missing);
  status(title.textContent,true);
 });
 tile.append(image);
 const cx=left+w/2,cy=top+h/2;
 const flip=' translate('+cx+' '+cy+') scale('+(node.fields.flip_h?-1:1)+' '+(node.fields.flip_v?-1:1)+') translate('+(-cx)+' '+(-cy)+')';
 const group=svgElement('g',{transform:transform+flip,'data-node':node.path,opacity:node.art.opacity??1});
 group.append(tile);return group;
}
function streetSign(label,transform){
 const [x,y,w,h]=label.rect,lines=label.text.split('\n'),lineHeight=label.size*1.35;
 const ax=[0,0.5,1][label.align]??0,ay=[0,0.5,1][label.valign]??0;
 const top=y+(h-lines.length*lineHeight)*ay;
 const text=svgElement('text',{transform,fill:label.color,'font-size':label.size,'font-weight':700,
  'text-anchor':['start','middle','end'][label.align]||'start','dominant-baseline':'central','pointer-events':'none'});
 lines.forEach((line,i)=>{
  const span=svgElement('tspan',{x:x+w*ax,y:top+(i+0.5)*lineHeight});
  span.textContent=line;
  text.append(span);
 });
 return text;
}
// Map the same five luminance stops as the Godot street shader, in sRGB.
// The lighting pass only runs in the game. Keep handles outside this group.
function streetToneFilter(tones,amount){
 const filter=svgElement('filter',{id:'streetTone','color-interpolation-filters':'sRGB'});
 const ramp=svgElement('feComponentTransfer');
 for(const [channel,name] of ['R','G','B'].entries()){
  ramp.append(svgElement('feFunc'+name,{type:'table',tableValues:tones.map(tone=>tone[channel]).join(' ')}));
 }
 filter.append(svgElement('feColorMatrix',{type:'saturate',values:0}),ramp,
  svgElement('feComposite',{operator:'arithmetic',in2:'SourceGraphic',k2:1-amount,k3:amount}));
 return filter;
}
function renderStreet(){
 const data=StreetEditor.document;if(!data)return;
 const view=StreetEditor.view||[0,0,4400,1700],states=new Map(),graphics=[],guides=[],pins=[];
 streetCanvas.setAttribute('viewBox',view.join(' '));
 const pinScale=1/(streetCanvas.getScreenCTM()?.a||1);
 for(const [order,node] of data.nodes.entries()){
  const parent=states.get(node.parent);
  const matrix=(parent?.matrix||new DOMMatrix()).multiply(sceneTransform(node.fields));
  const z=(parent?.z||0)+node.fields.z_index;
  const cutaway=$('streetInterior').checked;
  const visible=(parent?.visible??true)&&!streetDeleted(node.path)&&(node.name==='Interior'?cutaway:node.name==='Exterior'?!cutaway:node.fields.visible);
  states.set(node.path,{matrix,z,visible});
  if(!visible)continue;
  const transform='matrix('+[matrix.a,matrix.b,matrix.c,matrix.d,matrix.e,matrix.f].join(' ')+')';
  if($('streetArt').checked){
   if(node.polygon)graphics.push({z,order,element:svgElement('polygon',{points:node.polygon.map(p=>p.join(',')).join(' '),fill:node.color,transform,'pointer-events':'none'})});
   if(node.art&&node.art.opacity!==0&&node.fields.texture)graphics.push({z,order,element:streetArt(node,transform)});
   if(node.pending&&node.kind==='VEHICLE'){
    // Keep the preview attached to the root until Godot creates its child nodes.
    const sprite=data.vehicle.sprite;
    if(sprite.fields.texture&&sprite.fields.visible){
     const pose=matrix.multiply(sceneTransform(sprite.fields));
     graphics.push({z:z+sprite.fields.z_index,order,element:streetArt({...sprite,path:node.path},pose.toString())});
    }
   }
   // A shop sign can be a sibling following the facade, rather than a child of its sprite.
   for(const label of node.labels||[])graphics.push({z:z+label.z,order:(label.after_node??order)+0.5,element:streetSign(label,transform)});
  }
  if(node.pending&&node.kind==='VEHICLE'){
   if($('streetShapes').checked){
    const [x,y,width,height]=data.vehicle.interaction;
    guides.push(svgElement('rect',{x,y,width,height,transform,'data-node':node.path,class:'street-hit'}));
   }
   if($('streetMarkers').checked){
    const point=matrix.transformPoint(new DOMPoint(...data.vehicle.arrival));
    guides.push(svgElement('circle',{cx:point.x,cy:point.y,r:view[2]*0.005,'data-node':node.path,class:'street-marker'}));
   }
  }
  if($('streetShapes').checked||node.path===StreetEditor.selected){
   if(node.kind==='STORY_ZONE'){
    const r=node.fields.radius;
    guides.push(svgElement('rect',{x:-r,y:-210,width:r*2,height:210,transform,'data-node':node.path,class:'street-hit '+(node.path===StreetEditor.selected?'street-chosen':'')}));
   }
   if(node.bounds&&!node.fields.disabled){
    const [bx,by,bw,bh]=node.bounds,[w,h]=node.fields.shape_size||[bw,bh],x=bx+(bw-w)/2,y=by+(bh-h)/2;
    guides.push(svgElement('rect',{x,y,width:w,height:h,transform,'data-node':node.path,class:'street-hit '+(node.path===StreetEditor.selected?'street-chosen':'')}));
   }
  }
  if($('streetMarkers').checked||node.path===StreetEditor.selected){
   if(node.curve)guides.push(svgElement('polyline',{points:node.curve.map(p=>p.join(',')).join(' '),transform,'data-node':node.path,class:'street-curve'}));
   if(node.kind==='PICKUP'&&$('streetArt').checked){
    const pin=pickupPin(node,matrix,pinScale);
    if(node.path===StreetEditor.selected)pins.push(pin);else pins.unshift(pin);
   }else if(node.kind||node.type==='Marker2D'||node.path===StreetEditor.selected)guides.push(svgElement('circle',{cx:matrix.e,cy:matrix.f,r:view[2]*0.005,'data-node':node.path,class:node.path===StreetEditor.selected?'street-chosen':'street-marker'}));
  }
 }
 StreetEditor.matrices=states;
 const layer=svgElement('g',{'data-street-art':''});
 const rig=data.nodes.find(node=>node.fields.street_saturation!==undefined);
 const defs=svgElement('defs');
 if(rig&&states.get(rig.path)?.visible&&$('streetGrade').checked){
  const amount=rig.fields.street_saturation;
  if(rig.street_tones){
   defs.append(streetToneFilter(rig.street_tones,amount));
   layer.setAttribute('filter','url(#streetTone)');
  }else layer.style.filter='saturate('+amount+')';
 }
 layer.append(...graphics.sort((a,b)=>a.z-b.z||a.order-b.order).map(entry=>entry.element));
 streetCanvas.replaceChildren(defs,layer,...guides,...pins);
}
function resetStreetView(){
 const f=StreetEditor.document?.nodes[0].fields;if(!f)return;
 StreetEditor.view=[f.camera_limits[0]-100,f.camera_center_y-f.view_width*0.42,f.camera_limits[1]-f.camera_limits[0]+200,Math.max(1250,f.floor_y+680)];
 renderStreet();
}
function streetEntranceView(){
 const data=StreetEditor.document;if(!data)return;
 const station=data.nodes.find(node=>node.kind==='STATION'&&node.title===S.station)
  ||data.nodes.find(node=>node.kind==='STATION');
 const path=station?station.path+'/Arrival':'Spawn';
 const origin=StreetEditor.matrices.get(path)||StreetEditor.matrices.get(station?.path);
 const f=data.nodes[0].fields,[left,right]=f.camera_limits,w=f.view_width,h=w*9/16;
 const center=right-left<w?(left+right)/2:Math.max(left+w/2,Math.min(right-w/2,origin?.matrix.e??left));
 StreetEditor.view=[center-w/2,f.camera_center_y-h/2,w,h];
 renderStreet();
}
function streetPoint(event){return new DOMPoint(event.clientX,event.clientY).matrixTransform(streetCanvas.getScreenCTM().inverse())}
function streetChoices(key){
 if(key==='character_id')return Object.entries(S.project.characters||{}).filter(([id])=>id!=='narrator').map(([id,role])=>({id,name:role.name}));
 // Fixed pickups and the inspector can use reserved items. Random loot checks enabled separately.
 return (key==='enemy_id'?S.project.enemies:S.project.items).filter(entry=>!entry.deleted);
}
function pickupLabel(item){return item.enabled===false?item.name+'（预留）':item.name}
function pickupId(item){return item.runtime_id||item.id}
function pickupIcon(item){return item?.texture?'/asset?path='+encodeURIComponent(item.texture):''}
function renderPickupList(){
 const list=$('streetPickupList'),query=$('streetPickupSearch').value.trim().toLowerCase();
 const scroll=list.scrollTop;
 const entries=streetChoices('item_kind');
 const vehicle=StreetEditor.document?.vehicle;
 if(vehicle)entries.unshift({piece:'vehicle',name:'汽车',id:'vehicle',aliases:['车辆','废车','car'],texture:vehicle.sprite.fields.texture});
 const matches=entries.filter(item=>[pickupLabel(item),item.id,item.runtime_id,...(item.aliases||[]),S.project.categories?.[item.category]].join(' ').toLowerCase().includes(query));
 $('streetPickupCount').textContent=query?matches.length+' / '+entries.length:entries.length;
 list.replaceChildren();
 for(const item of matches){
  const card=document.createElement('button'),name=document.createElement('span');
  card.type='button';
  if(item.piece==='vehicle')card.dataset.piece='vehicle';
  else card.dataset.pickupId=pickupId(item);
  card.title=pickupLabel(item)+' · '+item.id+'\n'+(item.enabled===false?'可手动放置，不参与随机掉落':'拖到地图上放置');
  if(pickupIcon(item)){
   const image=document.createElement('img');
   image.alt='';image.draggable=false;image.src=pickupIcon(item);
   image.onerror=()=>image.replaceWith(document.createElement('span'));
   card.append(image);
  }else card.append(document.createElement('span'));
  name.textContent=item.name;card.append(name);
  card.onpointerdown=event=>startPickupDrag(event,item,card);
  list.append(card);
 }
 if(!matches.length){
  const empty=document.createElement('div');
  empty.className='empty';empty.textContent='没有匹配的物品';list.append(empty);
 }
 list.scrollTop=scroll;
}
$('streetPickupSearch').oninput=()=>{$('streetPickupList').scrollTop=0;renderPickupList()};

function pickupPin(node,matrix,scale){
 const id=node.fields.item_kind,chosen=node.path===StreetEditor.selected;
 const item=node.fields.special_loot?{name:'特殊物资刷新点'}:S.project.items.find(entry=>pickupId(entry)===id||entry.id===id||entry.aliases?.includes(id));
 const r=chosen?17:12,stroke=chosen?'#ffe6aa':'#ebc48f';
 const group=svgElement('g',{'data-node':node.path,class:'pickup-pin',transform:'translate('+matrix.e+' '+matrix.f+') scale('+scale+')'});
 const title=svgElement('title');title.textContent=(item?.name||id)+' · '+node.path;
 group.append(title,svgElement('path',{d:'M -4 -7 L 0 0 L 4 -7 Z',fill:stroke}),
  svgElement('rect',{x:-r,y:-2*r-6,width:2*r,height:2*r,rx:5,stroke,'stroke-width':chosen?2:1,fill:chosen?'#5c4539':'#282439'}));
 if(pickupIcon(item))group.append(svgElement('image',{href:pickupIcon(item),x:2-r,y:-2*r-4,width:2*r-4,height:2*r-4,'pointer-events':'none'}));
 else group.append(svgElement('circle',{cx:0,cy:-r-6,r:4,fill:stroke}));
 return group;
}

// Resolve against the rendered transforms, including pan, zoom, the basement and cutaway rooms.
function pickupTarget(event){
 const el=document.elementFromPoint(event.clientX,event.clientY);
 if(!streetCanvas.contains(el))return null;
 const cursor=streetPoint(event),states=StreetEditor.matrices,nodes=StreetEditor.document.nodes;
 let target=null;
 for(const group of nodes){
  if(!group.can_add||!states.get(group.path)?.visible)continue;
  const parent=nodes.find(node=>node.path===group.parent);
  const indoor=group.name==='Interior',room=states.get(parent.path).matrix;
  const local=cursor.matrixTransform(room.inverse());
  const [left,right]=indoor?parent.fields.interior_walk:parent.fields.walk_range;
  const y=indoor?0:parent.fields.floor_y;
  if(local.x<left||local.x>right)continue;
  const ground=new DOMPoint(local.x,y).matrixTransform(room);
  const distance=Math.abs(cursor.y-ground.y);
  if(target&&(distance>target.distance+1||(!indoor&&distance>=target.distance-1)))continue;
  const point=ground.matrixTransform(states.get(group.path).matrix.inverse());
  const position=[point.x,point.y].map(v=>Math.round(v*10)/10);
  if(!position.every(Number.isFinite))continue;
  const label=indoor?(parent.title||parent.name)+'室内':parent.path==='.'?'街道':parent.name;
  target={group,position,distance,label,anchor:ground.matrixTransform(streetCanvas.getScreenCTM())};
 }
 if(!target)return null;
 const box=streetCanvas.getBoundingClientRect();
 if(target.anchor.y<box.top||target.anchor.y>box.bottom)return null;
 return target;
}
function appendPlacementNode(change){
 const node={path:change.path+'/'+change.name,parent:change.path,name:change.name,title:change.fields.title,
  kind:change.piece.toUpperCase(),type:'Node2D',can_delete:true,pending:true,fields:change.fields};
 StreetEditor.document.nodes.push(node);
 return node;
}
function duplicateLoot(node){
 const fields=clone(node.fields);
 fields.stable_id='';
 fields.position[0]+=64;
 let name=node.name.slice(0,80)+'副本';
 for(let i=2;StreetEditor.document.nodes.some(n=>n.path===node.parent+'/'+name);i++)name=node.name.slice(0,80)+'副本'+i;
 const change={op:'add',path:node.parent,piece:node.kind.toLowerCase(),name,fields};
 StreetEditor.changes.push(change);
 selectStreetNode(appendPlacementNode(change).path);
 dirty();
}
function placeStreetPiece(item,target){
 const data=StreetEditor.document,base=item.name.replace(/[.:@\/"%\\]/g,'').trim().slice(0,80)||'物品';
 let name=base;
 for(let i=2;data.nodes.some(n=>n.path===target.group.path+'/'+name);i++)name=base+i;
 const vehicle=item.piece==='vehicle';
 const fields=vehicle?clone(data.vehicle.fields):{...clone(data.pickup_fields),item_kind:pickupId(item),spawn_chance:1};
 if(item.required_permit)Object.assign(fields,{refresh_policy:3,once_condition:1,special_loot:false});
 fields.position=target.position;
 const change={op:'add',path:target.group.path,piece:vehicle?'vehicle':'pickup',name,fields};
 StreetEditor.changes.push(change);
 const node=appendPlacementNode(change);
 selectStreetNode(node.path);
 document.querySelector('.street-properties').scrollTop=0;
 dirty();
 status('已放置 '+item.name+' · '+target.label+'，Ctrl+Z 撤销，Ctrl+S 保存。');
}

function startPickupDrag(event,item,card){
 if(event.button!==0||!event.isPrimary||EditHistory.blocked()||!StreetEditor.document)return;
 event.preventDefault();
 card.focus({preventScroll:true});
 EditSession.refresh();
 const ghost=document.createElement('div'),caption=document.createElement('span');
 ghost.className='pickup-ghost';ghost.hidden=true;
 const icon=card.querySelector('img');if(icon)ghost.append(icon.cloneNode());
 ghost.append(caption);document.body.append(ghost);
 card.setPointerCapture(event.pointerId);
 StreetEditor.drag={pickup:item,card,ghost,caption,id:event.pointerId};
 card.classList.add('dragging');document.body.classList.add('placing-pickup');
 EditHistory.buttons();
}
function cancelPickupDrag(){
 const drag=StreetEditor.drag;
 if(!drag?.pickup)return;
 StreetEditor.drag=null;
 drag.ghost.remove();drag.card.classList.remove('dragging');document.body.classList.remove('placing-pickup');
 if(drag.card.hasPointerCapture(drag.id))drag.card.releasePointerCapture(drag.id);
 EditHistory.buttons();
}
const pickupList=$('streetPickupList');
pickupList.onpointermove=event=>{
 const drag=StreetEditor.drag;
 if(!drag?.pickup||drag.id!==event.pointerId)return;
 const target=pickupTarget(event),ghost=drag.ghost;
 drag.caption.textContent=drag.pickup.name+(target?' · '+target.label:'');
 ghost.classList.toggle('snapped',!!target);
 ghost.style.left=(target?target.anchor.x:event.clientX+12)+'px';
 ghost.style.top=(target?target.anchor.y:event.clientY+12)+'px';
 ghost.hidden=false;
};
pickupList.onpointerup=event=>{
 const drag=StreetEditor.drag;
 if(!drag?.pickup||drag.id!==event.pointerId)return;
 const target=pickupTarget(event);
 cancelPickupDrag();
 if(target)placeStreetPiece(drag.pickup,target);
 else if(streetCanvas.contains(document.elementFromPoint(event.clientX,event.clientY)))status('请放在可步行范围内，并让地面出现在画面里。',true);
};
pickupList.onpointercancel=pickupList.onlostpointercapture=cancelPickupDrag;
window.addEventListener('blur',cancelPickupDrag);
document.addEventListener('keydown',event=>{if(event.key==='Escape')cancelPickupDrag()});
new ResizeObserver(()=>{if(streetCanvas.clientWidth&&StreetEditor.document)renderStreet()}).observe(streetCanvas);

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
  let path=event.target.closest('[data-node]')?.dataset.node;if(!path)return;
  // A saved car also has Art, Shape and Arrival nodes. Drag the car as a unit
  // unless the designer explicitly selected a child in the scene tree.
  if(path!==StreetEditor.selected){
   const car=StreetEditor.document.nodes.find(n=>n.kind==='VEHICLE'&&path.startsWith(n.path+'/'));
   if(car)path=car.path;
  }
  selectStreetNode(path);
  EditSession.refresh();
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
streetCanvas.onpointerup=streetCanvas.onpointercancel=streetCanvas.onlostpointercapture=()=>{
 const moved=StreetEditor.drag?.moved;StreetEditor.drag=null;
 if(moved){renderStreetFields();dirty()}
};
for(const id of ['streetInterior','streetArt','streetGrade','streetShapes','streetMarkers'])$(id).onchange=renderStreet;
$('streetSearch').oninput=()=>renderStreetTree();
$('streetFit').onclick=resetStreetView;
$('streetEntrance').onclick=streetEntranceView;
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
 const pending=StreetEditor.document.nodes.filter(n=>n.pending&&(n===node||n.path.startsWith(node.path+'/')));
 if(pending.length){
  StreetEditor.document.nodes=StreetEditor.document.nodes.filter(n=>!pending.includes(n));
  StreetEditor.changes=StreetEditor.changes.filter(change=>!pending.some(n=>n.fields===change.fields));
 }
 if(!node.pending)StreetEditor.changes.push({op:'delete',path:node.path});
 selectStreetNode(node.parent);dirty();
});
$('streetGodot').onclick=run(()=>openStreetAction('street-editor'));
$('streetPlay').onclick=run(()=>openStreetAction('preview'));
async function openStreetAction(action){
 if(EditSession.hasChanges()&&!await EditSession.ask())return;
 await api('/api/godot',{action,station:S.station});
 status((action==='preview'?'正在试玩 ':'正在 Godot 打开 ')+streetLabel());
}
