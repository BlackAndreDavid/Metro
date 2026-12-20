'use strict';
const $=id=>document.getElementById(id), clone=x=>structuredClone(x);
const S={project:null,station:'邮电新村'};
function status(text,error=false){$('status').textContent=text;$('status').style.color=error?'#ffaba0':'#a6dccc'}
async function api(path,data){const r=await fetch(path,data===undefined?{}:{method:'POST',headers:{'Content-Type':'application/json','X-Editor-Token':S.project.token},body:JSON.stringify(data)});const j=await r.json();if(!r.ok)throw Error(j.error||r.statusText);return j}
function run(fn){return async()=>{try{await fn()}catch(e){status(e.message,true)}}}
function option(select,value,text){const e=document.createElement('option');e.value=value;e.textContent=text;select.append(e)}
function choose(select,values,current,end=true){select.replaceChildren();if(end)option(select,'','结束');for(const v of values)option(select,v,v);select.value=current||''}

function button(text,action,className=''){
 const b=document.createElement('button');b.type='button';b.textContent=text;b.className=className;b.onclick=run(action);return b;
}
function svgElement(tag,attributes={}){
 const element=document.createElementNS('http://www.w3.org/2000/svg',tag);
 for(const [key,value] of Object.entries(attributes))element.setAttribute(key,value);
 return element;
}
function dirty(){$('dirty').textContent='● 未保存'}
const editorHeader=document.querySelector('header');
new ResizeObserver(()=>document.documentElement.style.setProperty('--editor-header-height',editorHeader.offsetHeight+'px')).observe(editorHeader);
window.addEventListener('DOMContentLoaded',run(async()=>{
 S.project=await api('/api/project');streetStations();
 await EditSession.navigate('storyEditor',async()=>{await StoryEditor.load();sessionViewBase('storyEditor')});
 status('已连接项目。');
}));
