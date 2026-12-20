'use strict';

const N={mode:'presentation',data:null,revision:null,layout:null,layoutRevision:null,layer:'line_grey',tile:0,line:0,station:'',viewport:[-3596,-311,8023,6275]};
const mapLayers={line_grey:'灰色线路',station_symbols:'站点符号',station_names:'站名'};
const mapBounds=[-3596,-311,8023,6275];

async function loadNetwork(mode=N.mode){
 if(mode==='topology'){
  const result=await api('/api/network-map');
  N.data=result.definition;N.revision=result.revision;N.line=0;
 }else{
  const [result,routes]=await Promise.all([api('/api/map-layout'),api('/api/network-map')]);
  N.data=routes.definition;N.revision=routes.revision;
  N.layout=result.definition;N.layoutRevision=result.revision;N.layer='line_grey';N.tile=0;N.viewport=[...mapBounds];
  N.station=N.layout.interactive_stations[0]||'';
 }
 N.mode=mode;renderNetwork();
}
function mapTiles(key){
 if(!key.startsWith('highlight/'))return N.layout.layers[key];
 return N.layout.layers.highlight_lines[key.split('/')[1]];
}
function setMapRect(element,rect){
 for(const [index,name] of ['x','y','width','height'].entries())element.setAttribute(name,rect[index]);
}
function mapInput(label,value,change,options={}){
 const wrapper=document.createElement('label');wrapper.textContent=label;
 const input=document.createElement('input');input.type=options.type||'number';input.value=value;input.min=options.min??'';input.max=options.max??'';input.step='any';
 input.onchange=()=>{if(input.type==='number'&&!Number.isFinite(input.valueAsNumber))return;change(input.type==='number'?input.valueAsNumber:input.value);dirty();renderNetwork()};
 wrapper.append(input);return wrapper;
}
function mapRectInputs(parent,rect,onChange){
 for(const [index,label] of ['X','Y','宽','高'].entries())parent.append(mapInput(label,rect[index],value=>{rect[index]=index>1?Math.max(1,value):value;onChange()}));
}
function drawOfficialMap(){
 const canvas=$('networkCanvas'),svg=svgElement('svg',{viewBox:N.viewport.join(' '),'aria-label':'Godot 正式线路图'});
 function draw(entries){
  for(const tile of entries){
   if(tile.visible===false)continue;
   const image=svgElement('image',{href:'/asset?path='+encodeURIComponent(tile.texture),preserveAspectRatio:'none',opacity:tile.opacity??1});
   setMapRect(image,tile.rect);svg.append(image);
  }
 }
 draw(mapTiles('line_grey'));
 if(N.layer.startsWith('highlight/'))draw(mapTiles(N.layer));
 else for(const [line, , stations] of N.data.lines){
  if(stations.includes(N.station))draw(N.layout.layers.highlight_lines[line]||[]);
 }
 draw(mapTiles('station_symbols'));draw(mapTiles('station_names'));
 for(const name of N.layout.interactive_stations){
  const station=N.layout.stations[name];if(!station)continue;
  const [x,y]=station.center;
  const hit=svgElement('rect',{fill:name===N.station?'#ffd08844':'transparent',stroke:name===N.station?'#ffd088':'#a7e5d7','stroke-width':5,'data-map-station':name});
  setMapRect(hit,station.hitbox||[x-46,y-34,96,68]);hit.append(Object.assign(svgElement('title'),{textContent:name}));
  hit.addEventListener('click',()=>{N.station=name;renderNetwork()});svg.append(hit);
 }
 const selected=mapTiles(N.layer)?.[N.tile];
 if(selected){const box=svgElement('rect',{fill:'none',stroke:'#f3c986','stroke-width':7,'stroke-dasharray':'20 16','pointer-events':'none'});setMapRect(box,selected.rect);svg.append(box)}
 canvas.replaceChildren(svg);
 svg.onwheel=event=>{
  event.preventDefault();
  const old=N.viewport, factor=event.deltaY<0?0.85:1.18;
  const w=Math.max(450,Math.min(17000,old[2]*factor)),h=old[3]*w/old[2];
  N.viewport=[old[0]+(old[2]-w)/2,old[1]+(old[3]-h)/2,w,h];
  svg.setAttribute('viewBox',N.viewport.join(' '));
 };
 let pan=null;
 svg.onpointerdown=event=>{
  if(event.button!==1&&event.button!==2)return;event.preventDefault();svg.setPointerCapture(event.pointerId);
  pan={point:[event.clientX,event.clientY],viewport:[...N.viewport]};
 };
 svg.onpointermove=event=>{
  if(!pan)return;
  const scale=Math.max(pan.viewport[2]/svg.clientWidth,pan.viewport[3]/svg.clientHeight);
  N.viewport=[pan.viewport[0]+(pan.point[0]-event.clientX)*scale,pan.viewport[1]+(pan.point[1]-event.clientY)*scale,...pan.viewport.slice(2)];
  svg.setAttribute('viewBox',N.viewport.join(' '));
 };
 svg.onpointerup=svg.onpointercancel=()=>{pan=null};
 svg.oncontextmenu=event=>event.preventDefault();
}
function renderNetwork(){
 const presentation=N.mode==='presentation';
 $('mapPresentation').hidden=!presentation;$('mapTopology').hidden=presentation;
 $('networkPresentationTab').classList.toggle('selected',presentation);$('networkTopologyTab').classList.toggle('selected',!presentation);
 if(!presentation){renderTopology();return}
 if(!N.layout)return;
 const layers=$('mapLayer');layers.replaceChildren();
 for(const [id,label] of Object.entries(mapLayers))option(layers,id,label);
 for(const id of Object.keys(N.layout.layers.highlight_lines))option(layers,'highlight/'+id,id+' 号线高亮');
 layers.value=N.layer;
 const tiles=$('mapTile'),entries=mapTiles(N.layer)||[];tiles.replaceChildren();
 entries.forEach((tile,index)=>option(tiles,index,tile.texture.split('/').at(-1)));tiles.value=N.tile;
 const box=$('mapTileFields');box.replaceChildren();const tile=entries[N.tile];
 if(tile){
  mapRectInputs(box,tile.rect,()=>{});
  box.append(mapInput('不透明度',tile.opacity??1,value=>tile.opacity=Math.min(1,Math.max(0,value)),{min:0,max:1}));
  const visible=document.createElement('button');visible.textContent=tile.visible===false?'启用贴图':'隐藏贴图';visible.onclick=()=>{tile.visible=tile.visible===false;dirty();renderNetwork()};box.append(visible);
  box.append(button('移除本贴图',()=>{if(!confirm('从正式图层移除此贴图？'))return;entries.splice(N.tile,1);N.tile=Math.max(0,N.tile-1);dirty();renderNetwork()}));
 }
 const stations=$('mapStation');stations.replaceChildren();
 for(const name of N.layout.interactive_stations)option(stations,name,name);stations.value=N.station;
 const hotspot=$('mapHotspotFields');hotspot.replaceChildren();
 if(N.station){
  const station=N.layout.stations[N.station], [x,y]=station.center;
  const rect=[...(station.hitbox||[x-46,y-34,96,68])];
  mapRectInputs(hotspot,rect,()=>{station.hitbox=rect});
  hotspot.append(button('恢复原热区',()=>{delete station.hitbox;dirty();renderNetwork()}));
 }
 drawOfficialMap();
}
function renderTopology(){
 if(!N.data)return;
 const field=$('mapRoute');field.replaceChildren();
 N.data.lines.forEach((line,index)=>option(field,index,line[0]+' 号线'));field.value=N.line;
 const line=N.data.lines[N.line];
 $('mapRouteStations').value=line?.[2].filter(point=>typeof point==='string').join('\n')||'';
 $('mapRouteColor').value='#'+(line?.[1]||'888888');
}
$('mapLayer').onchange=()=>{N.layer=$('mapLayer').value;N.tile=0;renderNetwork()};
$('mapTile').onchange=()=>{N.tile=Number($('mapTile').value);renderNetwork()};
$('mapStation').onchange=()=>{N.station=$('mapStation').value;renderNetwork()};
$('mapFit').onclick=()=>{N.viewport=[...mapBounds];drawOfficialMap()};
$('mapRoute').onchange=()=>{N.line=Number($('mapRoute').value);renderTopology()};
$('mapRouteColor').onchange=()=>{N.data.lines[N.line][1]=$('mapRouteColor').value.slice(1);dirty()};
$('mapRouteStations').onchange=run(()=>{
 const edited=$('mapRouteStations').value.split(/\r?\n/).map(name=>name.trim()).filter(Boolean);
 if(edited.length<2||edited.some(name=>!Object.hasOwn(N.data.stations,name))){
  renderTopology();throw Error('至少填写两个已登记的站名，每行一个。');
 }
 const line=N.data.lines[N.line],existing=line[2].filter(value=>typeof value==='string');
 if(JSON.stringify(existing)!==JSON.stringify(edited)){line[2]=edited;dirty()}
});
$('mapImageImport').onclick=run(async()=>{
 const file=$('mapImage').files[0];if(!file)throw Error('请选择 PNG 贴图');
 const data=await new Promise((resolve,reject)=>{const reader=new FileReader();reader.onload=()=>resolve(reader.result);reader.onerror=reject;reader.readAsDataURL(file)});
 const image=await api('/api/network-image',{id:'layout_'+crypto.randomUUID(),data});
 const layer=mapTiles(N.layer);layer.push({texture:image.texture,rect:[0,0,...image.size]});N.tile=layer.length-1;dirty();renderNetwork();
});
