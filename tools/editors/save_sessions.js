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
EditSession.refresh=function(){
 if(!this.key||this.depth)return;
 if(this.key!=='storyEditor'&&!this.busy&&this.timeline){
  const current=JSON.stringify(sessionData());
  if(current!==this.timeline.current){
   this.timeline.undo.push(this.timeline.current);
   if(this.timeline.undo.length>80)this.timeline.undo.shift();
   this.timeline.current=current;this.timeline.redo=[];
  }
 }
 try{const changed=this.hasChanges();updateSaveButtons(changed);$('dirty').textContent=(changed?'● 未保存 · ':'✓ 已保存 · ')+this.title();if(this.key==='networkView')N.dirty=changed}catch(error){updateSaveButtons(true);$('dirty').textContent='● 未保存';}
};
EditSession.title=function(){
 if(this.key?.startsWith('level/'))return S.station+' · 正式街景';
 if(this.key?.startsWith('catalog/'))return catalogTitles[C.kind]+' · '+(C.data?.name||C.data?.id);
 if(this.key==='storyEditor')return '剧情';
 return this.key==='networkView'?'正式线路地图':this.key==='mapTopology'?'行车连接':'总设置';
};
EditSession.enter=function(key){
 this.key=key;this.metadata={originalId:C.originalId,fresh:key.startsWith('catalog/')&&!C.originalId};
 this.baseline=sessionData();this.timeline={current:JSON.stringify(this.baseline),undo:[],redo:[]};this.refresh();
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
 this.timeline={current:JSON.stringify(sessionData()),undo:[],redo:[]};
 this.metadata.fresh=false;this.baseline=sessionData();this.refresh();
};
EditSession.save=async function(){
 if(this.busy)throw Error('正在保存，请稍候。');this.busy=true;updateSaveButtons(this.hasChanges());status('正在保存当前编辑项…');const unlock=lockSessionUI();
 try{
  const data=sessionData(),key=this.key;
  if(key==='storyEditor'){await StoryEditor.save(data);this.enter(key);status('剧情已保存');return true;}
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
  this.enter(sessionKey(sessionView()));this.metadata.fresh=false;this.refresh();status((key.startsWith('level/')?'关卡':key.startsWith('catalog/')?catalogTitles[C.kind]:'设置')+'已保存：'+this.title());return true;
 }finally{unlock();this.busy=false;this.refresh()}
};
const saveDialog=document.createElement('dialog');saveDialog.id='unsavedDialog';saveDialog.innerHTML='<h2>保存当前编辑项？</h2><p id="unsavedMessage"></p><p id="unsavedError" role="alert"></p><div class="bar"><button id="unsavedSave" class="primary">保存并离开</button><button id="unsavedDiscard">放弃修改</button><button id="unsavedCancel">取消</button></div>';document.body.append(saveDialog);
EditSession.ask=function(){
 if(this.pending)return this.pending;
 $('unsavedMessage').textContent=this.title()+' 有未保存的内容。';$('unsavedError').textContent='';
 this.pending=new Promise(resolve=>{
  const done=value=>{saveDialog.close();this.pending=null;if(!value)$('stations').value=S.station;resolve(value)};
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
dirty=function(){queueMicrotask(()=>EditSession.refresh())};
for(const type of ['input','change','click','pointerup'])document.addEventListener(type,()=>queueMicrotask(()=>EditSession.refresh()));
document.addEventListener('keydown',e=>{if((e.ctrlKey||e.metaKey)&&e.key.toLowerCase()==='s'){e.preventDefault();run(()=>EditSession.save())()}});
let editorClipboard;
document.addEventListener('keydown',event=>{
 const key=event.key.toLowerCase();
 if(!(event.ctrlKey||event.metaKey)||event.altKey||!['z','y','c','v'].includes(key))return;
 if(event.target.closest('input,textarea,[contenteditable]')||window.getSelection()?.toString()||document.querySelector('dialog[open]'))return;
 const session=EditSession;
 if(!session.key||session.busy||session.depth)return;
 event.preventDefault();
 if(session.key==='storyEditor'){
  if(key==='c')editorClipboard=StoryEditor.copySelection();
  if(key==='v')StoryEditor.pasteSelection(editorClipboard);
  if(key==='z'||key==='y')StoryEditor.stepHistory(key==='y'||event.shiftKey);
 }else{
  session.refresh();
  const history=session.timeline;
  if(key==='c')editorClipboard={document:session.key,value:history.current};
  else if(key==='v'){
   if(editorClipboard?.document===session.key)session.restoreDocument(JSON.parse(editorClipboard.value));
  }else{
   const redo=key==='y'||event.shiftKey;
   const from=redo?history.redo:history.undo,to=redo?history.undo:history.redo;
   if(from.length){
    to.push(history.current);history.current=from.pop();
    session.restoreDocument(JSON.parse(history.current));
   }
  }
 }
 session.refresh();
});
window.addEventListener('beforeunload',e=>{if(EditSession.hasChanges()){e.preventDefault();e.returnValue=''}});
// Initial data arrives asynchronously after script loading.
