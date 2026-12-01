'use strict';
const UIAuthor = {
 data:null, selected:new Set(), preview:false, visible:new Map(), history:[], exported:'',
 load(data){this.data=data;this.selected.clear();this.preview=false;$('uiPreview').textContent='试玩交互';$('uiPageId').value=data.id;this.render()},
 items(){return this.data.elements.filter(item=>this.selected.has(item.id))},
 changed(){EditSession.refresh();this.render()},
 choose(item,multiple){
  if(!multiple)this.selected.clear();
  if(multiple&&this.selected.has(item.id))this.selected.delete(item.id);else this.selected.add(item.id);
  this.render();
 },
 add(kind){
  const prefix={panel:'pnl',image:'img',label:'lbl',button:'btn'}[kind];
  let index=1;while(this.data.elements.some(item=>item.id===prefix+'_'+index))index++;
  const item={id:prefix+'_'+index,kind,rect:kind==='panel'?[260,160,480,320]:[32,32,180,48],
   text:{label:'标签',button:'按钮'}[kind]||'',visible:true,z:0};
  this.data.elements.push(item);this.choose(item,false);EditSession.refresh();
 },
 field(title,value,write,options){
  const label=document.createElement('label');label.textContent=title;
  const input=document.createElement(options?'select':'input');
  if(options)for(const [key,text] of options)option(input,key,text);
  else if(typeof value==='number'){input.type='number';input.step='any'}
  else if(typeof value==='boolean'){input.type='checkbox';input.checked=value}
  input.value=value;
  input.onchange=run(()=>{write(input.type==='checkbox'?input.checked:input.type==='number'?+input.value:input.value);this.changed()});
  label.append(input);$('uiInspector').append(label);
 },
 inspector(){
  const list=$('uiElements');list.replaceChildren();$('uiInspector').replaceChildren();
  for(const item of this.data.elements){
   const entry=button(item.id,()=>{},this.selected.has(item.id)?'selected':'');
   entry.onclick=event=>this.choose(item,event.ctrlKey||event.shiftKey);
   list.append(entry);
  }
  const items=this.items(), item=items[0];
  if(items.length!==1)return;
  const panels=this.data.elements.filter(p=>p.kind==='panel'&&p.id!==item.id).map(p=>[p.id,p.id]);
  this.field('组件 ID',item.id,id=>{
   if(!/^[a-z][a-z0-9_]{0,47}$/.test(id)||this.data.elements.some(e=>e!==item&&e.id===id))throw Error('组件 ID 无效或重复');
   for(const e of this.data.elements){if(e.target===item.id)e.target=id;if(e.parent===item.id)e.parent=id}
   this.selected.clear();this.selected.add(id);item.id=id;
  });
  if(item.kind!=='panel')this.field('父面板',item.parent||'',v=>item.parent=v,[['','页面'],...panels]);
  ['X','Y','宽','高'].forEach((name,index)=>this.field(name,item.rect[index],v=>item.rect[index]=index>=2?Math.max(1,v):v));
  this.field('绘制与点击顺序',item.z||0,v=>item.z=Math.trunc(v));
  this.field('初始可见',item.visible!==false,v=>item.visible=v);
  if(['label','button'].includes(item.kind))this.field('文字',item.text||'',v=>item.text=v);
  if(['image','button'].includes(item.kind))this.field('PNG 资源路径',item.texture||'',v=>item.texture=v);
  this.field('触发方式',item.trigger||'click',v=>item.trigger=v,[['click','点击'],['enter','鼠标移入'],['leave','鼠标移出'],['show','显示'],['hide','隐藏'],['down','按下'],['up','松开']]);
  this.field('动作',item.action||'none',v=>item.action=v,[['none','无'],['open','打开'],['close','关闭'],['switch','切换'],['back','返回']]);
  this.field('目标面板',item.target||'',v=>item.target=v,[['','未设置'],...this.data.elements.filter(e=>e.kind==='panel').map(e=>[e.id,e.id])]);
 },
 fire(item,trigger){
  if((item.trigger||'click')!==trigger)return;
  const set=(id,value)=>{
   if(!id||this.visible.get(id)===value)return;
   this.visible.set(id,value);
   const target=this.data.elements.find(element=>element.id===id);
   if(target)requestAnimationFrame(()=>{if(this.preview&&this.visible.get(id)===value)this.fire(target,value?'show':'hide')});
  };
  if(item.action==='open')set(item.target,true);
  if(item.action==='close')set(item.target||item.parent,false);
  if(item.action==='switch'&&item.parent&&item.target&&item.parent!==item.target){
   this.history.push(item.parent);set(item.parent,false);set(item.target,true);
  }
  if(item.action==='back'&&this.history.length){set(item.parent,false);set(this.history.pop(),true)}
  for(const element of $('uiCanvas').querySelectorAll('[data-ui-id]'))
   element.hidden=this.visible.get(element.dataset.uiId)===false;
 },
 render(){
  this.inspector();
  const host=$('uiCanvas');host.replaceChildren();
  const stage=document.createElement('div');stage.className='ui-stage';host.append(stage);
  stage.style.transform='scale('+host.clientWidth/1280+')';
  const nodes=new Map();
  const items=[...this.data.elements].sort((a,b)=>Number(Boolean(a.parent))-Number(Boolean(b.parent))||(a.z||0)-(b.z||0));
  for(const item of items){
   const node=document.createElement(item.kind==='button'?'button':'div');
   node.className='ui-element ui-'+item.kind;node.dataset.uiId=item.id;
   const [x,y,w,h]=item.rect;Object.assign(node.style,{left:x+'px',top:y+'px',width:w+'px',height:h+'px',zIndex:item.z||0});
   const parent=nodes.get(item.parent)||stage;parent.append(node);nodes.set(item.id,node);
   node.hidden=this.preview&&this.visible.get(item.id)===false;
   if(item.texture){const img=document.createElement('img');img.src='/asset?path='+encodeURIComponent(item.texture);img.alt='';node.append(img)}
   if(item.text)node.append(document.createTextNode(item.text));
   if(!this.preview&&(item.visible===false||this.data.elements.some(e=>e.id===item.parent&&e.visible===false)))node.classList.add('ui-hidden-preview');
   if(!this.preview&&this.selected.has(item.id))node.classList.add('ui-selected');
   if(this.preview){
    for(const [event,trigger] of [['click','click'],['pointerenter','enter'],['pointerleave','leave'],['pointerdown','down'],['pointerup','up']])
     node.addEventListener(event,e=>{e.stopPropagation();this.fire(item,trigger)});
   }else node.addEventListener('pointerdown',e=>this.drag(e,item,node));
  }
 },
 drag(event,item,node){
  event.stopPropagation();event.preventDefault();
  const multiple=event.ctrlKey||event.shiftKey;
  if(multiple){this.choose(item,true);return}
  if(!this.selected.has(item.id)){this.selected.clear();this.selected.add(item.id)}
  const elements=this.items().filter(e=>!this.selected.has(e.parent));
  const starts=elements.map(e=>[e,...e.rect.slice(0,2)]);
  const scale=$('uiCanvas').clientWidth/1280;
  const origin=[event.clientX,event.clientY];
  node.setPointerCapture(event.pointerId);
  const move=e=>{for(const [entry,x,y] of starts){entry.rect[0]=Math.round(x+(e.clientX-origin[0])/scale);entry.rect[1]=Math.round(y+(e.clientY-origin[1])/scale);const n=$('uiCanvas').querySelector('[data-ui-id="'+entry.id+'"]');n.style.left=entry.rect[0]+'px';n.style.top=entry.rect[1]+'px'}};
  node.addEventListener('pointermove',move);
  node.addEventListener('lostpointercapture',()=>{node.removeEventListener('pointermove',move);this.changed()},{once:true});
 },
};
const uiTab=button('UI 编辑',()=>EditSession.navigate('uiView',async()=>{
 const data=await api('/api/ui-layout');sessionViewBase('uiView');UIAuthor.load(data);
}));
$('settingsTab').before(uiTab);
const sceneButton=button('在 Godot 编辑街道场景',async()=>{
 const scene=S.project.registry.shared_map.layout;
 if(!scene)throw Error('共享地图尚未登记街道场景');
 await api('/api/godot',{action:'scene',scene});status('正在打开共享街道场景。');
});
$('previewGodot').after(sceneButton);
for(const kind of ['Panel','Image','Label','Button'])$('uiAdd'+kind).onclick=()=>UIAuthor.add(kind.toLowerCase());
$('uiPageId').oninput=()=>{UIAuthor.data.id=$('uiPageId').value;EditSession.refresh()};
$('uiDelete').onclick=()=>{
 const deleted=new Set(UIAuthor.selected);
 UIAuthor.data.elements=UIAuthor.data.elements.filter(item=>!deleted.has(item.id)&&!deleted.has(item.parent));
 const remaining=new Set(UIAuthor.data.elements.map(item=>item.id));
 for(const item of UIAuthor.data.elements)if(item.target&&!remaining.has(item.target)){item.target='';item.action='none'}
 UIAuthor.selected.clear();UIAuthor.changed();
};
$('uiPreview').onclick=()=>{
 UIAuthor.preview=!UIAuthor.preview;
 UIAuthor.visible=new Map(UIAuthor.data.elements.map(item=>[item.id,item.visible!==false]));
 UIAuthor.history=[];$('uiPreview').textContent=UIAuthor.preview?'返回布局编辑':'试玩交互';UIAuthor.render();
};
$('uiApplyScale').onclick=run(()=>{
 const items=UIAuthor.items(), scale=+$('uiScale').value;
 if(!items.length||!Number.isFinite(scale)||scale<0.1||scale>4)throw Error('先选择组件，整体倍率为 0.1–4');
 if(new Set(items.map(item=>item.parent||'')).size>1)throw Error('请选择同一父面板下的组件');
 const [left,top]=[0,1].map(i=>Math.min(...items.map(item=>item.rect[i])));
 for(const item of items){
  const [x,y,w,h]=item.rect;item.rect=[left+(x-left)*scale,top+(y-top)*scale,w*scale,h*scale];
  if(item.kind==='panel')for(const child of UIAuthor.data.elements.filter(e=>e.parent===item.id))child.rect=child.rect.map(n=>n*scale);
 }
 UIAuthor.changed();
});
$('uiImport').onclick=run(async()=>{
 const item=UIAuthor.items()[0], file=$('uiImageFile').files[0];
 if(UIAuthor.items().length!==1||!item||!['image','button'].includes(item.kind)||!file)throw Error('选择一个图片或按钮组件和 PNG 文件');
 const data=await new Promise((resolve,reject)=>{const reader=new FileReader();reader.onload=()=>resolve(reader.result);reader.onerror=reject;reader.readAsDataURL(file)});
 const id=UIAuthor.data.id+'_'+item.id+'_'+Date.now().toString(36);
 const result=await api('/api/content-image',{id:id.slice(-64).replace(/^[^a-z]+/,'ui_'),kind:'ui',data});
 item.texture=result.texture;UIAuthor.changed();
});
$('uiExport').onclick=run(async()=>{
 const result=await api('/api/ui-export',UIAuthor.data);UIAuthor.exported=result.scene;$('uiOpenGodot').disabled=false;status('已导出 '+result.scene);
});
$('uiOpenGodot').onclick=run(async()=>{await api('/api/godot',{action:'scene',scene:UIAuthor.exported});status('正在打开 Godot 场景。')});
new ResizeObserver(()=>{const stage=$('uiCanvas').firstElementChild;if(stage)stage.style.transform='scale('+($('uiCanvas').clientWidth/1280)+')'}).observe($('uiCanvas'));
