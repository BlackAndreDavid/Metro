'use strict';
function view(id){
 for(const viewId of ['storyEditor','levelView','networkView','settingsView'])$(viewId).hidden=viewId!==id;
 const storySelected=id==='storyEditor';
 $('storyEditorBtn').classList.toggle('selected',storySelected);
 if(storySelected)$('storyEditorBtn').setAttribute('aria-current','page');
 else{
  $('storyEditorBtn').removeAttribute('aria-current');
  window.StoryEditor?.stopPlayback();
 }
}
let godotPathEdited=false;
$('godotPath').addEventListener('input',()=>{godotPathEdited=true});
async function syncIntegrationPaths(preserveInput=false){
 const result=await api('/api/settings');S.project.settings=result.settings;
 if(!preserveInput||(!godotPathEdited&&document.activeElement!==$('godotPath')))$('godotPath').value=result.settings.godot_executable||'';
 $('projectPath').value=result.settings.project;$('editorPath').value=result.settings.editor_root;$('editorService').value=result.service.url||location.origin;
}
$('settingsTab').onclick=run(async()=>{view('settingsView');godotPathEdited=false;await syncIntegrationPaths()});
let syncingPaths=false;
setInterval(async()=>{if($('settingsView').hidden||syncingPaths)return;syncingPaths=true;try{await syncIntegrationPaths(true)}catch(_error){}finally{syncingPaths=false}},2000);
$('probeGodot').onclick=run(async()=>{const result=await api('/api/godot',{action:'probe'});$('godotResult').textContent='Godot '+result.version});
$('openGodot').onclick=run(()=>api('/api/godot',{action:'editor'}));
$('runGodot').onclick=run(()=>api('/api/godot',{action:'game'}));
