'use strict';

// Scene keys are station names or res:// paths. A new block has a local key until Godot saves it.
const streetGraphDialog=$('streetGraphDialog'),graphBoard=$('graphBoard');
const StreetGraph={model:null,base:null,revision:'',selected:'',edge:null,wire:false,source:null,
 view:null,drag:null,busy:false,undo:[],redo:[],sequence:0};
const BLOCK_X=168,BLOCK_Y=112;
function graphBlock(key){return StreetGraph.model.blocks.find(block=>block.key===key)}
function graphCell([x,y]){return StreetGraph.model.blocks.find(block=>block.cell[0]===x&&block.cell[1]===y)}
function graphIncident(key){return StreetGraph.model.links.filter(link=>link.ends.some(e=>e.station===key))}
function graphName(key){return graphBlock(key)?.name||key}
function graphLink(id){return StreetGraph.model.links.find(link=>link.id===id)}
function graphCenter(block){return [block.cell[0]*BLOCK_X,block.cell[1]*BLOCK_Y]}
function graphNotice(text,bad=false){$('graphMessage').textContent=text;$('graphMessage').classList.toggle('warning',bad)}
function graphHelp(){
 const g=StreetGraph;
 if(g.wire)return g.source?'起点为「'+graphName(g.source)+'」，点击另一格建立双向连接。':'依次点击两格，建立双向连接。';
 return '点空格新建普通街区，拖动换位。点击连线可改出口，双击街区可编辑街景。';
}
function streetGraphChanged(){return !!StreetGraph.model&&JSON.stringify(StreetGraph.model)!==JSON.stringify(StreetGraph.base)}
function graphLoad(data,selected){
 const g=StreetGraph;
 g.base={blocks:data.blocks,links:data.connections};
 g.closedStations=new Set(data.closed_stations);
 g.revision=data.revision;g.model=clone(g.base);g.undo=[];g.redo=[];
 g.selected=graphBlock(selected)?selected:g.model.blocks[0]?.key;
 g.edge=null;g.wire=false;g.source=null;g.drag=null;g.lastKey=null;g.lastAt=0;
}
function graphSnapshot(){
 const g=StreetGraph;return {model:clone(g.model),selected:g.selected,edge:g.edge};
}
function graphEdit(action,message){
 const g=StreetGraph;
 if(g.busy)return;
 const previous=graphSnapshot();action();
 if(JSON.stringify(previous.model)!==JSON.stringify(g.model)){
  g.undo.push(previous);if(g.undo.length>80)g.undo.shift();g.redo=[];
 }
 graphRender(message);
}
function graphHistory(redo){
 const g=StreetGraph,from=redo?g.redo:g.undo;
 if(!from.length||g.busy||g.drag)return;
 (redo?g.undo:g.redo).push(graphSnapshot());
 Object.assign(g,from.pop());g.source=null;
 graphRender(redo?'已重做。':'已撤销。');
}
function graphComponents(){
 const seen=new Set(),groups=[];
 for(const block of StreetGraph.model.blocks){
  if(seen.has(block.key))continue;
  const group=[block.key];seen.add(block.key);
  for(const key of group)for(const link of graphIncident(key))for(const end of link.ends){
   if(!seen.has(end.station)){seen.add(end.station);group.push(end.station)}
  }
  groups.push(group);
 }
 return groups;
}
function graphFit(){
 const points=StreetGraph.model.blocks.map(graphCenter);
 const xs=points.map(p=>p[0]),ys=points.map(p=>p[1]);
 const x=Math.min(...xs),y=Math.min(...ys);
 StreetGraph.view=[x-BLOCK_X*1.28,y-BLOCK_Y*1.28,Math.max(...xs)-x+BLOCK_X*2.56,Math.max(...ys)-y+BLOCK_Y*2.56];
 graphDraw();
}
function graphPoint(event){
 const p=new DOMPoint(event.clientX,event.clientY).matrixTransform(graphBoard.getScreenCTM().inverse());
 return [p.x,p.y];
}
function graphSnap([x,y]){return [Math.round(x/BLOCK_X),Math.round(y/BLOCK_Y)]}
function graphZoom(ratio,point){
 const [x,y,w,h]=StreetGraph.view,[px,py]=point||[x+w/2,y+h/2];
 if(w*ratio<BLOCK_X*2||Math.max(h,w)*ratio>Math.max(16000,StreetGraph.model.blocks.length*BLOCK_X*2))return;
 StreetGraph.view=[px+(x-px)*ratio,py+(y-py)*ratio,w*ratio,h*ratio];graphDraw();
}
function graphText(parent,label,x,y,cls){
 const t=svgElement('text',{x,y,class:cls,'dominant-baseline':'central'});t.textContent=label;parent.append(t);
}
function graphDraw(){
 const g=StreetGraph,[x,y,w,h]=g.view;
 graphBoard.setAttribute('viewBox',g.view.join(' '));
 const defs=svgElement('defs'),pattern=svgElement('pattern',{id:'graphGrid',patternUnits:'userSpaceOnUse',width:BLOCK_X,height:BLOCK_Y});
 pattern.append(svgElement('path',{d:'M84 0 V112 M0 56 H168',stroke:'#363348','stroke-width':1}),
  svgElement('path',{d:'M0 0 h6 M0 0 v6 M168 0 h-6 M168 0 v6 M168 112 h-6 M168 112 v-6 M0 112 h6 M0 112 v-6',stroke:'#645f78','stroke-width':2}));
 defs.append(pattern);
 const layer=svgElement('g');
 // Also cover any extra margin introduced by SVG preserveAspectRatio.
 layer.append(svgElement('rect',{x:x-w*3,y:y-h*3,width:w*7,height:h*7,fill:'url(#graphGrid)'}));
 const selected=graphBlock(g.selected),near=new Set(graphIncident(g.selected).flatMap(l=>l.ends.map(e=>e.station)));
 for(const link of g.model.links){
  const [a,b]=link.ends.map(e=>graphBlock(e.station));if(!a||!b)continue;
  const [x1,y1]=graphCenter(a),[x2,y2]=graphCenter(b),coords={x1,y1,x2,y2};
  const active=g.edge===link.id,line=svgElement('g',{'data-edge':link.id});
  const title=svgElement('title');title.textContent=a.name+' ↔ '+b.name+' · 点击编辑出口';
  line.append(title,svgElement('line',{...coords,stroke:'transparent','stroke-width':22}),
   svgElement('line',{...coords,stroke:active?'#ffd090':!g.edge&&(a===selected||b===selected)?'#7dcfbc':'#84819b','stroke-width':active?6:4,class:'graph-link'}));
  layer.append(line);
 }
 for(const block of g.model.blocks){
  const [cx,cy]=graphCenter(block),hasStation=block.stations.length>0;
  const active=block.key===(g.wire?g.source:g.selected),linked=near.has(block.key)&&!g.wire;
  const node=svgElement('g',{'data-block':block.key,transform:'translate('+cx+' '+cy+')',class:active?'active':''});
  const tip=svgElement('title');tip.textContent=block.name+'  ('+block.cell.join(', ')+')'+(hasStation?' · 站口 '+block.stations.join(' / '):' · 普通街区');
  node.append(tip,svgElement('rect',{x:-65,y:-36,width:130,height:72,rx:8,fill:active?'#594235':hasStation?'#30364d':'#302d41',
   stroke:active?'#ffc688':linked?'#7dcfbc':'#696581','stroke-width':active?3:1.6}));
  const caption=block.name.length>7?block.name.slice(0,6)+'…':block.name;
  graphText(node,caption,0,-11,'graph-label');
  const tag=hasStation?'站 · '+block.stations[0]:'◇ 普通街区';
  graphText(node,tag,0,15,hasStation?'graph-rail':'graph-street');
  layer.append(node);
 }
 if(g.drag?.dest){
  const [u,v]=g.drag.dest;
  layer.append(svgElement('rect',{x:u*BLOCK_X-77,y:v*BLOCK_Y-49,width:154,height:98,rx:9,fill:'#eaa75822',stroke:'#ffcb8b','stroke-width':3,'stroke-dasharray':'7 4'}));
 }
 graphBoard.replaceChildren(defs,layer);
}
function graphSelect(key,edge=null){StreetGraph.selected=key;StreetGraph.edge=edge;graphRender()}
function graphAddLink(a,b){
 const g=StreetGraph,id='draft-'+(++g.sequence);
 g.model.links.push({id,ends:[a,b].map(station=>({station,x:null,prompt:''}))});
 return id;
}
function graphConnect(a,b){
 const g=StreetGraph;g.source=null;g.wire=false;
 if(!a||!b||a===b)return graphSelect(a);
 const existing=graphIncident(a).find(l=>l.ends.some(e=>e.station===b));
 if(existing)return graphSelect(a,existing.id);
 graphEdit(()=>{g.selected=a;g.edge=graphAddLink(a,b)},'已添加双向连接。出口会自动避开路障，也可以在右栏指定位置。');
}
function graphNewCell(cell){
 const g=StreetGraph,blocks=g.model.blocks;
 const adjacent=blocks.filter(b=>Math.abs(b.cell[0]-cell[0])+Math.abs(b.cell[1]-cell[1])===1);
 const neighbor=adjacent.find(b=>b.key===g.selected)||adjacent[0];
 const join=$('graphAuto').checked&&neighbor;
 let n=1;while(blocks.some(b=>b.name==='新街区 '+n))n++;
 graphEdit(()=>{
  const block={key:'draft-block-'+(++g.sequence),cell,name:'新街区 '+n,stations:[]};
  blocks.push(block);g.selected=block.key;g.edge=null;
  if(join)graphAddLink(neighbor.key,block.key);
 },join?'已建普通街区，连接到「'+neighbor.name+'」。':'已建普通街区。点「连接两格」设置出入口。');
 $('graphName').focus({preventScroll:true});$('graphName').select();
}
function graphMove(key,cell){
 const block=graphBlock(key),other=graphCell(cell);
 if(other===block)return;
 graphEdit(()=>{if(other)other.cell=block.cell;block.cell=cell;StreetGraph.selected=key;StreetGraph.edge=null},
  other?'两格已交换位置，原有连接保留。':'已移动街区，原有连接保留。');
}
graphBoard.oncontextmenu=e=>e.preventDefault();
graphBoard.onwheel=e=>{e.preventDefault();if(!StreetGraph.drag)graphZoom(e.deltaY<0?0.84:1/0.84,graphPoint(e))};
graphBoard.onpointerdown=e=>{
 const g=StreetGraph;if(g.busy||g.drag||!e.isPrimary)return;
 const key=e.target.closest('[data-block]')?.dataset.block,edge=e.target.closest('[data-edge]')?.dataset.edge;
 g.drag={id:e.pointerId,key,edge,pan:e.button===1||e.button===2,start:graphPoint(e),px:e.clientX,py:e.clientY};
 graphBoard.setPointerCapture(e.pointerId);
};
graphBoard.onpointermove=e=>{
 const g=StreetGraph,d=g.drag;if(!d||d.id!==e.pointerId)return;
 if(!d.moved&&Math.hypot(e.clientX-d.px,e.clientY-d.py)<5)return;
 d.moved=true;
 const p=graphPoint(e);
 if(d.pan){g.view[0]+=d.start[0]-p[0];g.view[1]+=d.start[1]-p[1];graphDraw()}
 else if(d.key&&!g.wire){
  const dest=graphSnap(p);
  if(String(dest)!==String(d.dest)){d.dest=dest;graphDraw()}
 }
};
graphBoard.onpointerup=e=>{
 const g=StreetGraph,d=g.drag;if(!d||d.id!==e.pointerId)return;
 const p=graphPoint(e),cell=graphSnap(p);g.drag=null;
 if(d.pan||document.elementFromPoint(e.clientX,e.clientY)?.closest('svg')!==graphBoard)return graphDraw();
 if(d.moved||Math.hypot(e.clientX-d.px,e.clientY-d.py)>=5){
  g.lastKey=null;graphDraw();if(d.key&&!g.wire)graphMove(d.key,cell);return;
 }
 if(d.key){
  if(!g.wire){
   const again=g.lastKey===d.key&&performance.now()-g.lastAt<380;
   g.lastKey=d.key;g.lastAt=performance.now();
   if(again&&!streetGraphChanged())return run(()=>openGraphStreet(d.key))();
   return graphSelect(d.key);
  }
  if(g.source)return graphConnect(g.source,d.key);
  g.source=d.key;g.selected=d.key;g.edge=null;graphRender();
 }else if(d.edge)graphSelect(graphLink(d.edge).ends[0].station,d.edge);
 else if(!g.wire&&!graphCell(cell))graphNewCell(cell);
};
graphBoard.onpointercancel=graphBoard.onlostpointercapture=()=>{
 if(StreetGraph.drag){StreetGraph.drag=null;graphDraw()}
};
function graphField(parent,label,value,type,write){
 const wrap=document.createElement('label'),input=document.createElement('input');
 input.type=type;input.value=value??'';input.maxLength=type==='text'?200:60;
 input.oninput=()=>{$('graphSave').disabled=false;$('graphSave').textContent='保存总图 · 未保存'};
 input.onchange=()=>{
  const before=graphSnapshot();write(input);
  if(JSON.stringify(before.model)===JSON.stringify(StreetGraph.model))return graphUpdate();
  StreetGraph.undo.push(before);if(StreetGraph.undo.length>80)StreetGraph.undo.shift();
  StreetGraph.redo=[];graphDraw();graphUpdate();
 };
 wrap.append(label,input);parent.append(wrap);return input;
}
function graphInspector(){
 const g=StreetGraph,block=graphBlock(g.selected),link=graphLink(g.edge);
 const form=$('graphInspector'),list=$('graphConnections'),station=$('graphNewStation'),other=$('graphOtherStation');
 form.replaceChildren();list.replaceChildren();station.replaceChildren();other.replaceChildren();
 $('graphPairForm').hidden=!!link||!block;$('graphStationForm').hidden=!!link||!block||block.stations.length>0;
 const title=document.createElement('h3');form.append(title);
 if(link){
  title.textContent='双向出口';
  for(const end of link.ends){
   const box=document.createElement('fieldset'),legend=document.createElement('legend');
   legend.textContent=graphName(end.station);box.append(legend);
   const x=graphField(box,'出口 X',end.x,'number',el=>{end.x=el.value===''?null:el.valueAsNumber});
   x.placeholder='自动安排';x.step='any';
   graphField(box,'交互提示',end.prompt,'text',el=>{end.prompt=el.value.trim()}).placeholder='自动显示目的地';
   form.append(box);
  }
  const del=button('移除这条连接',()=>graphEdit(()=>{
   g.model.links=g.model.links.filter(l=>l!==link);g.edge=null;
  },'已移除双向出口，可撤销。'),'graph-remove');
  del.id='graphRemove';form.append(del,button('返回街区',()=>graphSelect(g.selected)));
  return;
 }
 if(!block){title.textContent='请点一个空格';return}
 title.textContent=block.stations.length?'地铁站街区':'普通街区';
 const input=graphField(form,'街区名称',block.name,'text',el=>{block.name=el.value.trim()||block.name;el.value=block.name});
 input.id='graphName';input.maxLength=60;
 const row=document.createElement('div');row.className='graph-row';
 for(const [index,axis] of ['X','Y'].entries()){
  const field=graphField(row,'格子 '+axis,block.cell[index],'number',el=>{
   const v=el.valueAsNumber;
   if(!Number.isInteger(v)||Math.abs(v)>100000){el.value=block.cell[index];return}
   const next=[...block.cell];next[index]=v;
   const other=graphCell(next);if(other)other.cell=block.cell;
   block.cell=next;graphFit();
  });
  field.id='graphCell'+axis;
 }
 form.append(row);
 if(block.stations.length){
  const note=document.createElement('p');note.textContent='站口 · '+block.stations.join(' / ');form.append(note);
 }else{
  option(station,'','选择尚未放置的站点');
  const used=new Set(g.model.blocks.flatMap(b=>b.stations));
  for(const name of S.project.stations)if(!used.has(name)&&!g.closedStations.has(name))option(station,name,name);
  $('graphCreate').disabled=station.options.length<2;
 }
 const jump=button('编辑这条街景',()=>openGraphStreet(block.key),'primary');jump.id='graphJump';form.append(jump);
 const incident=graphIncident(block.key);
 const neighbors=new Set(incident.flatMap(l=>l.ends.map(end=>end.station)));
 for(const b of g.model.blocks)if(b!==block&&!neighbors.has(b.key))option(other,b.key,b.name);
 $('graphConnect').disabled=!other.options.length;
 const caption=document.createElement('h3');caption.textContent='步行出口 · '+incident.length;list.append(caption);
 for(const l of incident){
  const to=l.ends.find(end=>end.station!==block.key);if(!to)continue;
  const [x,y]=graphBlock(to.station).cell;
  const dx=x-block.cell[0],dy=y-block.cell[1];
  const arrow=Math.abs(dy)>=Math.abs(dx)?(dy>0?'↓':'↑'):(dx>0?'→':'←');
  list.append(button(arrow+'  '+graphName(to.station),()=>graphSelect(block.key,l.id)));
 }
}
function graphUpdate(){
 const g=StreetGraph,groups=graphComponents(),count=g.model.blocks.length,dirty=streetGraphChanged();
 const stations=g.model.blocks.filter(b=>b.stations.length).length;
 $('graphStats').textContent=count+' 个街区 · '+stations+' 个带站 · '+g.model.links.length+' 条连接 · '+(groups.length===1?'全部互通':groups.length+' 片未连通');
 $('graphStats').classList.toggle('warning',groups.length>1);
 $('graphUndo').disabled=!g.undo.length;$('graphRedo').disabled=!g.redo.length;
 $('graphSave').disabled=!dirty;$('graphSave').textContent=dirty?'保存总图 · 未保存':'✓ 已保存';
 $('graphArrange').setAttribute('aria-pressed',!g.wire);
 $('graphWire').setAttribute('aria-pressed',g.wire);
 graphBoard.classList.toggle('wiring',g.wire);
}
function graphRender(message){
 graphInspector();graphDraw();graphUpdate();graphNotice(message||graphHelp());
}
function graphRequest(){
 const g=StreetGraph,base=g.base,cells={},bindings={},names={},additions=[],changes=[];
 for(const b of g.model.blocks){
  const old=base.blocks.find(v=>v.key===b.key);
  if(!old)additions.push({key:b.key,name:b.name});
  else if(old.name!==b.name)names[b.key]=b.name;
  if(String(old?.cell)!==String(b.cell))cells[b.key]=b.cell;
  if(!old?.stations.length&&b.stations.length)bindings[b.key]=b.stations[0];
 }
 for(const link of base.links)if(!graphLink(link.id))changes.push({action:'remove',id:link.id});
 for(const link of g.model.links){
  const old=base.links.find(l=>l.id===link.id);
  if(old&&JSON.stringify(old)===JSON.stringify(link))continue;
  const ends=Object.fromEntries(link.ends.map(e=>[e.station,{x:e.x,prompt:e.prompt}]));
  if(old)changes.push({action:'edit',id:link.id,ends});
  else changes.push({action:'connect',from:link.ends[0].station,to:link.ends[1].station,ends});
 }
 return {action:'layout',revision:g.revision,additions,bindings,names,cells,changes};
}
async function saveStreetGraph(){
 const g=StreetGraph;
 if(g.busy||g.drag)return false;
 document.activeElement?.blur();
 if(!streetGraphChanged())return true;
 g.busy=true;streetGraphDialog.inert=true;graphNotice('正在保存街区和双向出口…');
 let committed=false;
 try{
  const data=await api('/api/street-graph',graphRequest());
  committed=true;
  const current=data.created[S.station]||S.station;
  graphLoad(data,data.created[g.selected]||g.selected);
  S.project.native_streets=data.stations;
  S.project.street_labels=Object.fromEntries(data.blocks.map(b=>[b.key,b.name]));
  S.station=current;streetStations();
  graphRender('已保存总图，正在更新街景。');
  await readStreet(current);EditSession.enter('level/'+current);
  graphNotice('总图与街景已保存。可继续摆放，或选中街区打开街景。');return true;
 }catch(error){
  graphNotice((committed?'总图已保存，请重新读取街景。':'未保存。')+error.message,true);return false;
 }finally{streetGraphDialog.inert=false;g.busy=false}
}
async function openGraphStreet(key){
 if(StreetGraph.busy)return;
 if(streetGraphChanged()){graphNotice('请先保存总图，再打开街景。',true);return}
 streetGraphDialog.close();
 await switchStreet(key);
}
function closeStreetGraph(){
 const g=StreetGraph;
 if(g.busy)return;
 if(g.wire||g.drag){g.drag=null;g.wire=false;g.source=null;graphRender();return}
 document.activeElement?.blur();
 if(streetGraphChanged()&&!confirm('总图还没有保存。放弃这次改动并关闭？'))return;
 streetGraphDialog.close();
}
async function openStreetGraph(){
 if(EditSession.hasChanges()&&!await EditSession.ask())return;
 const g=StreetGraph;if(g.busy)return;
 g.busy=true;
 try{
  const data=await api('/api/street-graph');
  if(!data.blocks)throw Error('请重新启动内容编辑器以加载街区总图。');
  graphLoad(data,S.station);streetGraphDialog.showModal();graphFit();graphRender();
 }finally{g.busy=false}
}
$('streetGraphTop').onclick=$('streetGraph').onclick=run(openStreetGraph);
$('networkGraph').onclick=run(async()=>{
 await switchStreet(S.station);
 if(sessionView()==='levelView')await openStreetGraph();
});
$('graphCreate').onclick=()=>{
 const block=graphBlock(StreetGraph.selected),station=$('graphNewStation').value;
 if(!station||!block||block.stations.length){graphNotice('先从列表选择地铁站。');return}
 graphEdit(()=>{
  block.stations=[station];
  if(/^新街区 \d+$/.test(block.name))block.name=station+'站';
 },'已放置「'+station+'」站口。保存后可进入街景微调站口位置。');
};
$('graphConnect').onclick=()=>graphConnect(StreetGraph.selected,$('graphOtherStation').value);
$('graphSave').onclick=saveStreetGraph;
$('graphUndo').onclick=()=>graphHistory(false);$('graphRedo').onclick=()=>graphHistory(true);
$('graphClose').onclick=closeStreetGraph;
streetGraphDialog.oncancel=event=>{event.preventDefault();closeStreetGraph()};
$('graphFit').onclick=graphFit;
$('graphSmaller').onclick=()=>graphZoom(1.25);
$('graphBigger').onclick=()=>graphZoom(0.8);
$('graphWire').onclick=$('graphArrange').onclick=e=>{
 StreetGraph.wire=e.target.id==='graphWire';StreetGraph.source=null;StreetGraph.edge=null;graphRender();
};
document.addEventListener('keydown',e=>{
 if(!streetGraphDialog.open||e.isComposing||!(e.ctrlKey||e.metaKey))return;
 const key=e.key.toLowerCase();
 if(!['s','z','y'].includes(key)||key!=='s'&&textField(e.target))return;
 e.preventDefault();
 if(key==='s')saveStreetGraph();else graphHistory(key==='y'||e.shiftKey);
});
