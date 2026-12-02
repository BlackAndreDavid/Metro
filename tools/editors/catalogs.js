'use strict';
// Shared visual catalogue editors: definitions stay separate from level placements.
const C={kind:'enemies',data:null,images:new Map(),drag:null};
const catalogTitles={enemies:'怪物',items:'物品'};
function referenceItem(id){return S.project.items.find(item=>[item.id,item.runtime_id,...(item.aliases||[])].includes(id))}
function itemNames(item){return [item.id,item.runtime_id,...(item.aliases||[])].filter(Boolean)}
function catalogEntries(){return S.project[C.kind]||[]}
function imageFor(path){if(!path)return null;if(!C.images.has(path)){const image=new Image();image.onload=()=>{drawCatalogPreview()};image.src='/asset?path='+encodeURIComponent(path);C.images.set(path,image)}return C.images.get(path)}
function field(object,key,label,type='number',min=null,max=null){const wrap=document.createElement('label'),input=document.createElement('input');wrap.textContent=label;input.type=type;if(type==='checkbox')input.checked=object[key]===true;else input.value=object[key]??'';input.dataset.field=key;if(min!==null)input.min=min;if(max!==null)input.max=max;if(type==='number')input.step='any';input.oninput=()=>{if(object===C.data?.texture_binding)C.bindingPending=null;object[key]=type==='checkbox'?input.checked:type==='number'?+input.value:input.value;dirty();drawCatalogPreview()};wrap.append(input);return wrap}
function group(title,items){const section=document.createElement('fieldset'),legend=document.createElement('legend');legend.textContent=title;section.append(legend);const fields=document.createElement('div');fields.className='fields';for(const element of items)fields.append(element);section.append(fields);return section}
// Items and furniture author the same storage definition.
function storageFields(data,tagged=false){
 const section=document.createElement('fieldset'),legend=document.createElement('legend');legend.textContent='储物功能';section.append(legend);
 const label=document.createElement('label'),toggle=document.createElement('input');toggle.type='checkbox';toggle.id=tagged?'itemStorageTag':'furnitureStorageEnabled';toggle.checked=tagged?(data.tags||[]).includes('storage'):!!data.storage;label.textContent=tagged?'储物类标签（可装备到背包栏）':'具有储物功能';label.append(toggle);section.append(label);
 toggle.onchange=()=>{if(tagged){data.tags=(data.tags||[]).filter(tag=>tag!=='storage');if(toggle.checked)data.tags.push('storage')}if(toggle.checked)data.storage??={width:4,height:4};else if(tagged)delete data.storage;else data.storage=null;renderCatalogForm();dirty()};
 if(toggle.checked){section.append(field(data.storage,'width','储物格宽','number',1,16),field(data.storage,'height','储物格高','number',1,16));const dimensions=document.createElement('span');dimensions.dataset.storageCapacity='';dimensions.textContent=tagged?'容量独立于物品占位，装备后生效。':'容量独立于家具的布置占位。';section.append(dimensions)}
 return section;
}
function viewCatalog(kind){C.kind=kind;view('catalogView');$('catalogHeading').textContent=catalogTitles[kind]+'目录';const first=catalogEntries().find(e=>!e.deleted)||catalogEntries()[0];if(first)selectCatalog(first);else newCatalog();renderCatalogCards()}
const baseView=view;view=function(id){baseView(id);$('catalogView').hidden=id!=='catalogView'};
$('enemyTab').onclick=()=>viewCatalog('enemies');$('itemTab').onclick=()=>viewCatalog('items');
function renderCatalogCards(){const box=$('catalogCards');box.replaceChildren();for(const data of catalogEntries().filter(e=>!e.deleted||$('showArchived').checked)){const card=button((data.deleted?'已删除 · ':'')+data.name,()=>selectCatalog(data),'customer-card'+(C.data?.id===data.id?' selected':''));card.dataset.catalogId=data.id;const texture=data.sprite?.texture||data.texture;if(texture){const image=document.createElement('img');image.src='/asset?path='+encodeURIComponent(texture);image.alt=data.name;card.prepend(image)}box.append(card)}}
function selectCatalog(data){C.data=clone(data);C.originalId=data.id;C.previewRotated=false;C.previewMirrored=false;renderCatalogForm();renderCatalogCards()}
function renderCatalogForm(){
 const data=C.data;if(!data)return;
 const form=$('catalogForm');form.hidden=false;$('catalogPreview').hidden=false;$('contentUpload').parentElement.hidden=false;$('artChoices').parentElement.hidden=false;form.replaceChildren();
 $('catalogTitle').textContent=catalogTitles[C.kind]+' · '+data.name;
 $('archiveCatalog').textContent=data.deleted?'恢复条目':'－ 删除（归档）';
 const id=field(data,'id','稳定ID','text');id.querySelector('input').readOnly=C.kind!=='items'&&(catalogEntries().some(e=>e.id===data.id));if(C.kind==='items')attachItemIdCheck(id);form.append(id,field(data,'name','名称','text'),field(data,'enabled','启用','checkbox'));
 if(C.kind==='enemies'){
  const s=data.sprite,m=data.movement,a=data.alert,k=data.attack;
  form.append(group('素材与碰撞',[field(s,'texture','贴图路径','text'),...['frames','fps','width','height','collision_width','collision_height'].map((key,i)=>field(s,key,['帧数','帧率','显示宽','显示高','碰撞宽','碰撞高'][i], 'number',1)),field(s,'faces_left','原图朝左','checkbox')]),group('行动',[...['patrol_speed','patrol_min','patrol_max','wait_seconds','chase_speed','chase_seconds'].map((key,i)=>field(m,key,['巡逻速度','最短移动秒数','最长移动秒数','停留秒数','追踪速度','警觉移动秒数'][i],'number',0))]),group('警觉',[...['cone_length','cone_angle','circle_radius','visual_gain','sound_gain','decay_per_second'].map((key,i)=>field(a,key,['前向视锥长度','视锥角度','圆形半径','每0.1秒视觉增长','每0.1秒声音增长','每秒警觉下降'][i],'number',0))]),group('扑击',[...['range','speed','duration','time_penalty','slow_seconds','slow_multiplier','recovery','jump_height'].map((key,i)=>field(k,key,['触发距离','扑击速度','扑击秒数','扣除探索秒数','减速持续秒数','速度倍率','攻击后停留秒数','扑起高度'][i],'number',0))]));
 }else if(C.kind==='items'){
  form.append(field(data,'texture','物品贴图','text'),field(data,'price','基础价格','number',0),field(data,'rarity','稀有度0～3','number',0,3));data.active_use??={action:'none',amount:25};const effects=document.createElement('div');for(const [action,label]of Object.entries({none:'无主动效果',drink:'饮水',eat:'进食',heal:'治疗'}))effects.append(button(label,()=>{data.active_use.action=action;renderCatalogForm();dirty()},data.active_use.action===action?'selected':''));effects.append(field(data.active_use,'amount','效果数值（治疗生命）','number',1,100));form.append(effects);const types=document.createElement('div');types.className='object-palette';for(const category of ['none',...Object.keys(S.project.categories)])types.append(button(category==='none'?'非交易物品':S.project.categories[category],()=>{data.category=category;renderCatalogForm();dirty()},data.category===category?'selected':''));form.append(types,storageFields(data,true));renderItemFootprint(form);
 }
 renderArtChoices();drawCatalogPreview();
}
function newCatalog(){let number=1;const prefix=C.kind==='enemies'?'enemy':'item';while(catalogEntries().some(e=>e.id===prefix+'_'+number))number++;const id=prefix+'_'+number;
 if(C.kind==='enemies')C.data={...clone(S.project.enemies[0]),id,name:'新怪物',deleted:false,enabled:true};
 else if(C.kind==='items')C.data={id,name:'新物品',enabled:true,texture:'res://assets/textures/temp/items/supply_crate.png',price:20,width:1,height:1,rarity:0,category:'materials'};
 C.originalId="";C.previewRotated=false;C.previewMirrored=false;renderCatalogForm();dirty();
}
$('newCatalog').onclick=newCatalog;$('showArchived').onchange=renderCatalogCards;
function spritePath(){return C.kind==='enemies'?C.data.sprite.texture:C.data.texture}
function setSpritePath(path,frames=1){if(C.kind==='enemies'){C.data.sprite.texture=path;C.data.sprite.frames=frames}else C.data.texture=path;C.images.delete(path);renderCatalogForm();document.querySelector('details:has(#artChoices)').open=false;dirty()}
function renderArtChoices(){const box=$('artChoices');box.replaceChildren();const category=C.kind==='enemies'?'monsters':C.kind==='items'?'items':null;for(const art of S.project.art.filter(a=>!category||a.category===category)){const card=button(art.id,()=>setSpritePath(art.texture,art.frames),'customer-card');card.dataset.art=art.id;const image=document.createElement('img');image.src='/asset?path='+encodeURIComponent(art.texture);image.alt=art.id;card.prepend(image);box.append(card)}}
$('uploadContent').onclick=run(async()=>{const file=$('contentUpload').files[0];if(!file)throw Error('先选择PNG');const raw=await new Promise((resolve,reject)=>{const r=new FileReader();r.onload=()=>resolve(r.result);r.onerror=reject;r.readAsDataURL(file)});const response=await api('/api/content-image',{kind:C.kind,id:C.data.id,data:raw});setSpritePath(response.texture,C.kind==='enemies'?C.data.sprite.frames:1)});
function drawCatalogPreview(){
 if(!C.data)return;const canvas=$('catalogPreview'),ctx=canvas.getContext('2d');ctx.clearRect(0,0,600,340);ctx.fillStyle='#191927';ctx.fillRect(0,0,600,340);
 const image=imageFor(spritePath());
 if(C.kind==='items'){drawItemBoundPreview(ctx,image)}else if(image?.complete&&image.naturalWidth){const frames=C.kind==='enemies'?C.data.sprite.frames:1,w=image.naturalWidth/frames,h=image.naturalHeight,scale=Math.min(400/w,270/h);ctx.drawImage(image,0,0,w,h,300-w*scale/2,310-h*scale,w*scale,h*scale);if(C.kind==='enemies'&&PreviewVisibility.collision){const s=C.data.sprite,fit=Math.min(400/s.width,270/s.height);ctx.strokeStyle='#ee8d81';ctx.strokeRect(300-s.collision_width*fit/2,310-s.collision_height*fit,s.collision_width*fit,s.collision_height*fit)}else{ctx.strokeStyle='#a6dccc';for(let y=0;y<C.data.height;y++)for(let x=0;x<C.data.width;x++)ctx.strokeRect(20+x*24,20+y*24,24,24)}}
}
// Customer indices remain stable for existing saves; removal is reversible archival.
const archiveCustomer=button('－ 删除当前顾客（归档）',async()=>{if(!S.project.customers.some(c=>c.id===S.customer.id)){showCustomer(S.project.customers.find(c=>!c.deleted)||S.project.customers[0]);status('新建顾客草稿已移除。');return}await api('/api/catalog/archive',{catalog:'customers',id:S.customer.id,deleted:!S.customer.deleted});S.project=await api('/api/project');showCustomer(S.project.customers.find(c=>c.id===S.customer.id));customerCards();status('顾客目录已更新；旧存档索引保留。')});$('newCustomer').after(archiveCustomer);
const archiveToggle=document.createElement('label'),archiveCheck=document.createElement('input');archiveCheck.type='checkbox';archiveToggle.textContent='显示已删除顾客';archiveToggle.append(archiveCheck);archiveCustomer.after(archiveToggle);
const originalCards=customerCards;customerCards=function(){const all=S.project.customers;S.project.customers=all.filter(c=>!c.deleted||archiveCheck.checked);originalCards();S.project.customers=all;archiveCustomer.textContent=S.customer?.deleted?'恢复当前顾客':'－ 删除当前顾客（归档）'};archiveCheck.onchange=customerCards;
if(S.project){customerCards()}

function renderCustomerTradeItems(){
 if(!S.customer||!S.project)return;
 for(const side of ['buy','sell']){
  const box=$(side+'Categories');box.querySelectorAll('details').forEach(e=>{const label=e.querySelector('label[data-trade-category-label]');if(label)box.append(label);e.remove()});
  for(const category of Object.keys(S.project.categories)){
   const details=document.createElement('details'),summary=document.createElement('summary');const label=box.querySelector(`input[data-category][value="${category}"]`)?.closest('label');if(label){label.dataset.tradeCategoryLabel=category;summary.append(label)}summary.append(document.createTextNode(' · 具体物品与权重'));details.dataset.tradeCategory=category;details.append(summary);
   if(side==='sell'){const header=document.createElement('div');header.className='trade-sell-row';for(const text of ['物品','权重','最少','最多']){const cell=document.createElement('strong');cell.textContent=text;header.append(cell)}details.append(header)}
   const configured=S.customer[side+'_item_weights']?.[category];
   for(const item of S.project.items.filter(i=>i.category===category&&!i.deleted&&i.enabled!==false)){
    const label=document.createElement('label'),weight=document.createElement('input');weight.type='number';weight.min=0;weight.max=100000;weight.step=.1;weight.value=configured?(configured[itemNames(item).find(name=>Object.hasOwn(configured,name))]??0):1;weight.dataset.tradeItem=item.id;weight.dataset.tradeSide=side;
    label.textContent=item.name;weight.oninput=()=>{S.customer[side+'_item_weights']??={};const weights=S.customer[side+'_item_weights'];if(!weights[category]){weights[category]={};for(const input of details.querySelectorAll('input[data-trade-item]'))weights[category][input.dataset.tradeItem]=+input.value}for(const name of itemNames(item))if(name!==item.id)delete weights[category][name];weights[category][item.id]=+weight.value;dirty()};label.append(weight);
    if(side==='sell'){
     label.classList.add('trade-sell-row');const quantities=S.customer.sell_item_counts?.[category]||{},existing=quantities[itemNames(item).find(name=>Object.hasOwn(quantities,name))]||{min:2,max:2};
     for(const key of ['min','max']){const input=document.createElement('input');input.type='number';input.min=0;input.max=100;input.step=1;input.value=existing[key];input.dataset.tradeCount=key;input.dataset.countItem=item.id;input.title=input.getAttribute('aria-label')||`${item.name} 数量${key==='min'?'下限':'上限'}`;input.setAttribute('aria-label',input.title);input.oninput=()=>{S.customer.sell_item_counts??={};S.customer.sell_item_counts[category]??={};const values=S.customer.sell_item_counts[category];values[item.id]??={...existing};values[item.id][key]=+input.value;for(const name of itemNames(item))if(name!==item.id)delete values[name];dirty()};label.append(input)}
    }
    details.append(label);
   }
   const hint=document.createElement('p');hint.textContent='权重0表示不参与。出售数量填写下限/上限，相同数值为固定数量；未设置时每种2件。';details.append(hint);box.append(details);
  }
 }
}
const tradeDetailsCustomer=showCustomer;showCustomer=function(c){tradeDetailsCustomer(c);renderCustomerTradeItems()};
if(S.project)renderCustomerTradeItems();

function checkItemId(){
 if(C.kind!=='items')return true;const value=C.data.id,original=C.originalId??'';
 const duplicate=S.project.items.some(i=>i.id!==original&&[i.id,i.runtime_id,...(i.aliases||[])].includes(value));
 const valid=/^[a-z][a-z0-9_-]{0,63}$/.test(value)&&!duplicate;const note=$('itemIdStatus');if(note){note.textContent=duplicate?'ID 已占用（包含旧ID），请更换':valid?'ID 可用':'ID 须以小写英文开头，最多64位，可含数字、下划线和短横线';note.style.color=valid?'#a6dccc':'#ffaba0'}return valid;
}
function attachItemIdCheck(label){const note=document.createElement('small');note.id='itemIdStatus';label.append(note);label.querySelector('input').addEventListener('input',checkItemId);queueMicrotask(checkItemId)}
