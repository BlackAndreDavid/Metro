'use strict';
// A session owns a whole editable document, including its nested inspectors.
const EditSession={key:null,baseline:null,metadata:null,depth:0,pending:null,busy:false,closeDecision:'idle'};
function lockSessionUI(){const elements=[...document.querySelectorAll('main,header,#saveDock,dialog:not(#unsavedDialog)')].map(element=>[element,element.inert]);for(const [element] of elements)element.inert=true;return ()=>{for(const [element,inert]of elements)element.inert=inert}}
function sessionKey(viewId){
 if(viewId==='levelView')return 'level/'+S.station;
 if(viewId==='catalogView')return 'catalog/'+C.kind+'/'+(C.originalId||C.data?.id||'new');
 if(viewId==='networkView'&&N.mode==='topology')return 'mapTopology';
 return viewId;
}
function sessionView(){return ['storyEditor','levelView','catalogView','networkView','settingsView'].find(id=>!$(id).hidden)}
function sessionData(){
 if(EditSession.key?.startsWith('catalog/'))return {deleted:false,...clone(C.data)};
 if(EditSession.key?.startsWith('level/')){return clone(StreetEditor.changes)}
 if(EditSession.key==='networkView')return clone(N.layout);
 if(EditSession.key==='mapTopology')return clone(N.data);
 if(EditSession.key==='storyEditor')return StoryEditor.data();
 if(EditSession.key==='settingsView')return {godot_executable:$('godotPath').value.trim()};
 return null;
}
// Keep document history separate from the saved baseline and from view-only changes.
// Each step holds its own selection so undoing a deletion can select the restored node.
function editCursor(key){
 if(key.startsWith('level/'))return StreetEditor.selected;
 if(key==='storyEditor')return StoryEditor.cursor();
 if(key==='networkView')return {layer:N.layer,tile:N.tile,station:N.station};
 if(key==='mapTopology')return {line:N.line};
}
function applyEditFrame(key,frame){
 const value=JSON.parse(frame.text);
 if(key.startsWith('level/'))restoreStreetDraft(value,frame.cursor);
 else if(key==='storyEditor')StoryEditor.restoreEdit(value,frame.cursor,frame.text!==JSON.stringify(EditSession.baseline));
 else if(key.startsWith('catalog/')){
  C.data=value;C.bindingPending=null;
  renderCatalogForm();renderCatalogCards();
 }else if(key==='networkView'||key==='mapTopology'){
  if(key==='networkView')N.layout=value;else N.data=value;
  Object.assign(N,frame.cursor);renderNetwork();
 }else if(key==='settingsView'){
  $('godotPath').value=value.godot_executable;
  godotPathEdited=true;
 }
}
function textField(target){
 return target?.isContentEditable||target?.matches?.('textarea, input:not([type]), input:is([type=text],[type=search],[type=number],[type=url],[type=email],[type=password],[type=tel])');
}
const EditHistory={
 past:[],future:[],current:null,group:null,
 reset(keep=false){
  if(!keep){this.past=[];this.future=[]}
  this.group=null;
  this.current=null;
 },
 dragging(){
  return StreetEditor.drag||G.drag||window.StoryEditor?.dragging();
 },
 blocked(){
  return !EditSession.key||EditSession.depth||EditSession.busy||EditSession.pending||
   this.dragging()||document.querySelector('dialog[open]');
 },
 buttons(invalid=false){
  const blocked=Boolean(invalid||this.blocked());
  $('undoEdit').disabled=blocked||!this.past.length;
  $('redoEdit').disabled=blocked||!this.future.length;
  for(const action of ['undo','redo']){
   const button=document.querySelector('#storyEditor [data-do="'+action+'"]');
   if(button)button.disabled=$(action+'Edit').disabled;
  }
 },
 observe(serialized,input){
  if(this.dragging()||EditSession.busy)return;
  const key=EditSession.key,cursor=editCursor(key);
  // Street patches are small even in big scenes. Only snapshot fields on a real edit.
  if(this.current&&this.signature===serialized){
   this.current={text:this.current.text,cursor};
   return;
  }
  const text=key.startsWith('level/')?JSON.stringify(streetDraft()):serialized;
  const next={text,cursor};
  if(this.current&&text!==this.current.text){
   let group=textField(input)?input:null;
   if(group&&group===this.group&&this.past.length){
    const last=this.past.at(-1);
    if(last.before.text===text){this.past.pop();group=null}
    else last.after=next;
   }else{
    this.past.push({before:this.current,after:next});
    if(this.past.length>80)this.past.shift();
   }
   this.group=group;
   this.future=[];
  }
  this.current=next;this.signature=serialized;
 },
 move(redo=false){
  if(this.blocked())return;
  EditSession.refresh();
  const from=redo?this.future:this.past,to=redo?this.past:this.future;
  const action=redo?'重做':'撤销';
  if(!from.length){status('没有可'+action+'的操作');return}
  if($(redo?'redoEdit':'undoEdit').disabled)return;
  const step=from.at(-1);
  EditSession.depth++;
  try{
   applyEditFrame(EditSession.key,redo?step.after:step.before);
   to.push(from.pop());
   this.reset(true);
  }finally{
   EditSession.depth--;EditSession.refresh();
  }
  status('已'+action+' · '+EditSession.title());
 },
};
EditSession.hasChanges=function(){
 if(!this.key||this.baseline===null)return false;
 try{return this.metadata?.fresh||JSON.stringify(sessionData())!==JSON.stringify(this.baseline)}catch(_error){return true}
};
function updateSaveButtons(changed){
 for(const id of ['saveAll','saveCatalog','saveLevel','saveSettings','networkSave']){
  const button=$(id);button.classList.toggle('save-dirty',changed);button.classList.toggle('save-clean',!changed);
  const caption=EditSession.busy?'正在保存…':changed?(EditSession.key?.startsWith('level/')?'保存场景 · 未保存':'保存 · 未保存'):'✓ 已保存';
  if(button.textContent!==caption)button.textContent=caption;
  const title=(changed?'保存当前编辑项：':'当前编辑项已保存：')+EditSession.title();if(button.title!==title)button.title=title;
 }
}
EditSession.refresh=function(input){
 if(!this.key||this.depth)return;
 let serialized;
 try{serialized=JSON.stringify(sessionData())}
 catch(error){updateSaveButtons(true);$('dirty').textContent='● 未保存';EditHistory.buttons(true);return}
 const changed=this.metadata?.fresh||serialized!==JSON.stringify(this.baseline);
 updateSaveButtons(changed);
 $('dirty').textContent=(changed?'● 未保存 · ':'✓ 已保存 · ')+this.title();
 if(this.key==='networkView'||this.key==='mapTopology'){
  N.dirty=changed;
  $('networkState').textContent=changed?'地图有未保存的修改':'✓ 地图已保存';
 }
 EditHistory.observe(serialized,input);
 EditHistory.buttons();
};
EditSession.title=function(){
 if(this.key?.startsWith('level/'))return streetLabel()+' · 正式街景';
 if(this.key?.startsWith('catalog/'))return catalogTitles[C.kind]+' · '+(C.data?.name||C.data?.id);
 if(this.key==='storyEditor')return '剧情';
 return this.key==='networkView'?'正式线路地图':this.key==='mapTopology'?'行车连接':'总设置';
};
EditSession.enter=function(key,keepHistory=false){
 EditHistory.reset(keepHistory&&key===this.key);
 this.key=key;this.metadata={originalId:C.originalId,fresh:key.startsWith('catalog/')&&!C.originalId};
 this.baseline=sessionData();this.refresh();
};
EditSession.execute=function(key,action){
 this.depth++;let result;
 try{result=action()}catch(error){this.depth--;throw error}
 const finish=value=>{this.enter(typeof key==='function'?key():key);return value};
 if(result?.then){const unlock=lockSessionUI();return result.finally(()=>{this.depth--;unlock()}).then(finish)}
 this.depth--;return finish(result);
};
EditSession.restoreDocument=function(value){
 this.depth++;
 try{
  if(this.key.startsWith('catalog/')){selectCatalog(value);C.originalId=this.metadata.originalId}
  else if(this.key==='storyEditor')StoryEditor.restore(value);
  else if(this.key.startsWith('level/')){
   loadStreet(clone(StreetEditor.saved),true);
   for(const change of value)if(change.op==='set'){
    const node=StreetEditor.document.nodes.find(candidate=>candidate.path===change.path);
    if(node)node.fields[change.field]=change.value;
   }
   StreetEditor.changes=value;renderStreetTree();renderStreetFields();renderStreet();
  }
  else if(this.key==='networkView'){N.layout=value;renderNetwork()}
  else if(this.key==='mapTopology'){N.data=value;renderNetwork()}
  else $('godotPath').value=value.godot_executable;
 }finally{this.depth--}
};
EditSession.discard=function(){
 this.restoreDocument(clone(this.baseline));
 EditHistory.reset();this.metadata.fresh=false;this.baseline=sessionData();this.refresh();
};
EditSession.save=async function(){
 if(streetGraphDialog.open)return saveStreetGraph();
 if(this.busy||this.depth||EditHistory.dragging())throw Error('请先完成当前操作。');
 document.activeElement?.blur();
 this.refresh();this.busy=true;EditHistory.buttons();updateSaveButtons(this.hasChanges());status('正在保存当前编辑项…');const unlock=lockSessionUI();
 try{
  const data=sessionData(),key=this.key;
  if(key==='storyEditor'){await StoryEditor.save(data);this.enter(key,true);status('剧情已保存');return true;}
  if(key.startsWith('catalog/')){
   if(C.kind==='items'&&!checkItemId())throw Error('请修正重复或无效的物品ID');
   await api(C.kind==='items'?'/api/item':'/api/enemy',C.kind==='items'?{...data,_original_id:C.originalId??''}:data);
   C.originalId=data.id;
  }
  else if(key.startsWith('level/')){
   if(data.length)loadStreet(await api('/api/street',{station:S.station,changes:data,revision:StreetEditor.document.revision}),true);
  }else if(key==='networkView'){
   const result=await api('/api/map-layout',{definition:data,revision:N.layoutRevision});N.layout=result.definition;N.layoutRevision=result.revision;renderNetwork();
  }else if(key==='mapTopology'){
   const result=await api('/api/network-map',{definition:data,revision:N.revision});N.revision=result.revision;
  }else if(key==='settingsView'){const result=await api('/api/settings',data);S.project.settings=result.settings;godotPathEdited=false}
  S.project=await api('/api/project');
  if(key.startsWith('catalog/')){renderCatalogCards()}
  if(key==='networkView'||key==='mapTopology'){streetStations();$('networkState').textContent='✓ 地图已保存'}
  // Godot assigns new node paths and stable IDs when packing added or deleted pieces.
  const structureChanged=key.startsWith('level/')&&data.some(change=>change.op!=='set');
  this.enter(sessionKey(sessionView()),!structureChanged);this.metadata.fresh=false;this.refresh();status((key.startsWith('level/')?'关卡':key.startsWith('catalog/')?catalogTitles[C.kind]:'设置')+'已保存：'+this.title());return true;
 }finally{unlock();this.busy=false;this.refresh()}
};
const saveDialog=document.createElement('dialog');saveDialog.id='unsavedDialog';saveDialog.innerHTML='<h2>保存当前编辑项？</h2><p id="unsavedMessage"></p><p id="unsavedError" role="alert"></p><div class="bar"><button id="unsavedSave" class="primary">保存并离开</button><button id="unsavedDiscard">放弃修改</button><button id="unsavedCancel">取消</button></div>';document.body.append(saveDialog);
EditSession.ask=function(){
 if(this.pending)return this.pending;
 $('unsavedMessage').textContent=this.title()+' 有未保存的内容。';$('unsavedError').textContent='';
 this.pending=new Promise(resolve=>{
  const done=value=>{saveDialog.close();this.pending=null;if(!value)$('stations').value=S.station;this.refresh();resolve(value)};
  $('unsavedSave').onclick=async()=>{for(const b of saveDialog.querySelectorAll('button'))b.disabled=true;try{await this.save();done(true)}catch(error){$('unsavedError').textContent='保存失败：'+error.message;status(error.message,true)}finally{for(const b of saveDialog.querySelectorAll('button'))b.disabled=false}};
  $('unsavedDiscard').onclick=()=>{this.discard();done(true)};
  $('unsavedCancel').onclick=()=>done(false);
  saveDialog.oncancel=e=>{e.preventDefault();if(!this.busy)done(false)};
  saveDialog.showModal();$('unsavedCancel').focus();
 });return this.pending;
};
EditSession.navigate=function(key,action,force=false){
 if(this.depth)return action();
 if(this.pending||this.busy)return;
 const target=typeof key==='function'?key():key;
 if(!force&&target===this.key)return action();
 const proceed=()=>this.execute(key,action);
 if(this.hasChanges())return this.ask().then(ok=>ok?proceed():undefined);
 return proceed();
};
EditSession.requestClose=function(){
 if(this.closeDecision==='waiting')return;
 if(streetGraphDialog.open)document.activeElement?.blur();
 if(streetGraphDialog.open&&(StreetGraph.busy||streetGraphChanged())){
  this.closeDecision='cancelled';
  graphNotice('请先保存总图，或关闭总图并放弃改动。',true);
  return;
 }
 this.closeDecision='waiting';
 try{Promise.resolve(this.hasChanges()?this.ask():true).then(ok=>{this.closeDecision=ok?'approved':'cancelled'})}catch(error){this.closeDecision='cancelled';status(error.message,true)}
};
window.EditorSession=EditSession;
// Guard document entry points, not individual field changes or nested dialogue turns.
const sessionViewBase=view;view=function(id){
 if(id==='levelView')return switchStreet(S.station);
 return EditSession.navigate(sessionKey(id),()=>sessionViewBase(id));
};
function switchStreet(station,force=false){
 return EditSession.navigate('level/'+station,async()=>{
  if(force||!StreetEditor.document||S.station!==station){
   try{await readStreet(station)}
   catch(error){$('stations').value=S.station;throw error}
  }
  sessionViewBase('levelView');
  renderPickupList();
 },force);
}
const sessionCatalogView=viewCatalog;viewCatalog=function(kind){
 if(sessionView()==='catalogView'&&C.kind===kind)return;
 return EditSession.navigate(()=>sessionKey('catalogView'),()=>sessionCatalogView(kind),true);
};
const sessionSelectCatalog=selectCatalog;selectCatalog=function(data){if(!EditSession.depth&&sessionView()==='catalogView'&&EditSession.key==='catalog/'+C.kind+'/'+data.id)return;return EditSession.navigate('catalog/'+C.kind+'/'+data.id,()=>sessionSelectCatalog(data))};
const sessionNewCatalog=newCatalog;newCatalog=function(){return EditSession.navigate(()=>sessionKey('catalogView'),()=>sessionNewCatalog(),true)};$('newCatalog').onclick=run(newCatalog);
$('stations').onchange=run(()=>switchStreet($('stations').value));
// These tab handlers must await the guard before performing asynchronous loads.
$('levelTab').onclick=run(()=>switchStreet(S.station));
$('storyEditorBtn').onclick=run(()=>{if(sessionView()!=='storyEditor')return EditSession.navigate('storyEditor',async()=>{await StoryEditor.load();sessionViewBase('storyEditor')})});
function switchMap(mode,force=false){
 const key=mode==='topology'?'mapTopology':'networkView';
 if(!force&&sessionView()==='networkView'&&N.mode===mode)return;
 return EditSession.navigate(key,async()=>{await loadNetwork(mode);sessionViewBase('networkView')},force);
}
$('networkTab').onclick=run(()=>switchMap('presentation'));
$('networkPresentationTab').onclick=run(()=>switchMap('presentation'));
$('networkTopologyTab').onclick=run(()=>switchMap('topology'));
$('settingsTab').onclick=run(()=>EditSession.navigate('settingsView',async()=>{sessionViewBase('settingsView');godotPathEdited=false;await syncIntegrationPaths()}));
$('networkReload').onclick=run(()=>switchMap(N.mode,true));
$('streetReload').onclick=run(async()=>{S.project=await api('/api/project');streetStations();await switchStreet(S.station,true)});
$('buildingTab').onclick=run(async()=>{await switchStreet(S.station);if(sessionView()==='levelView'){$('streetSearch').value='BUILDING';renderStreetTree()}});
for(const id of ['saveAll','saveCatalog','saveLevel','saveSettings','networkSave'])$(id).onclick=run(()=>EditSession.save());
$('saveCatalog').textContent='保存当前编辑项';$('saveAll').textContent='保存当前编辑项';
$('archiveCatalog').onclick=()=>{C.data.deleted=!C.data.deleted;renderCatalogForm();dirty()};
dirty=function(){
 const input=document.activeElement;
 queueMicrotask(()=>EditSession.refresh(input));
};
document.addEventListener('input',e=>EditSession.refresh(e.target));
document.addEventListener('focusout',()=>{EditHistory.group=null});
for(const type of ['change','click','pointerup','pointercancel','lostpointercapture'])document.addEventListener(type,()=>queueMicrotask(()=>EditSession.refresh()));
streetGraphDialog.addEventListener('close',()=>EditSession.refresh());
$('undoEdit').onclick=run(()=>EditHistory.move());
$('redoEdit').onclick=run(()=>EditHistory.move(true));
let editorClipboard;
document.addEventListener('keydown',e=>{
 if(e.defaultPrevented||e.isComposing||e.keyCode===229||e.altKey||!(e.ctrlKey||e.metaKey))return;
 const key=e.key.toLowerCase();
 if(key==='s'){
  e.preventDefault();
  if(!EditHistory.blocked())run(()=>EditSession.save())();
  return;
 }
 if(!['z','y','c','v'].includes(key)||textField(e.target)||EditHistory.blocked()||window.getSelection()?.toString())return;
 if(key==='c'||key==='v'){
  const session=EditSession;
  e.preventDefault();
  session.refresh();
  if(session.key==='storyEditor'){
   if(key==='c')editorClipboard=StoryEditor.copySelection();
   else StoryEditor.pasteSelection(editorClipboard);
  }else if(key==='c'){
   editorClipboard={document:session.key,frame:clone(EditHistory.current)};
  }else if(editorClipboard?.document===session.key&&editorClipboard.frame){
   applyEditFrame(session.key,editorClipboard.frame);
  }
  session.refresh();
  return;
 }
 e.preventDefault();
 run(()=>EditHistory.move(key==='y'||e.shiftKey))();
});
window.addEventListener('beforeunload',e=>{if(EditSession.hasChanges()||(streetGraphDialog.open&&streetGraphChanged())){e.preventDefault();e.returnValue=''}});
// Initial data arrives asynchronously after script loading.
