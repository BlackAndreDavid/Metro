// Reuse the desktop editor's project, HTTP token and atomic file writer.
(() => {
  const dialog = document.createElement('dialog')
  dialog.id = 'storyEditor'
  dialog.innerHTML = `<style>
#storyEditor{color:#edeaf6;background:#211d30;border:1px solid #574d70;border-radius:12px;width:min(1400px,96vw);height:91vh;padding:0}
#storyEditor::backdrop{background:#0c091ace}
#storyEditor .st-head{display:flex;gap:10px;align-items:center;padding:13px;background:#302942;flex-wrap:wrap}
#storyEditor .st-msg{color:#ffda98;flex:1}
#storyEditor .st-columns{display:grid;grid-template-columns:21% 45% 34%;height:calc(100% - 74px)}
#storyEditor .st-columns>div{min-width:0;overflow:auto;padding:16px;border-right:1px solid #51475e}
#storyEditor .st-list button{display:block;text-align:left;width:100%;margin:5px 0}
#storyEditor .st-list button.active{border-color:#f4cf8c;color:#ffda98;background:#493e5e}
#storyEditor .st-pair{display:grid;grid-template-columns:1fr 1fr;gap:10px}
#storyEditor label{display:block;min-width:0;margin:10px 0;color:#cac1db}
#storyEditor :is(input,select,textarea){display:block;width:100%;margin-top:5px}
#storyEditor textarea{line-height:1.6;resize:vertical;white-space:pre-wrap}
#storyEditor .st-bubble{background:#161425;border-left:4px solid #ffda98;padding:18px;min-height:120px;line-height:1.7;overflow-wrap:anywhere}
#storyEditor .st-bubble strong{display:block;color:#f7d28c}
#storyEditor .st-row{display:flex;gap:8px;flex-wrap:wrap;margin:12px 0}
#storyEditor summary{cursor:pointer;color:#ffda98}
#storyEditor .st-small{font-size:13px;color:#bcb1ce;line-height:1.6}
</style>
<div class="st-head"><strong>主线对话</strong><button data-do="new">新节点</button><button data-do="copy">复制</button><button data-do="undo">撤销</button><button data-do="redo">重做</button><span class="st-msg" role="status"></span><button data-do="save">保存剧情</button><button data-do="close">关闭</button></div>
<div class="st-columns">
<div><input id="stSearch" placeholder="搜编号、标题或台词"><div class="st-list"></div></div>
<div>
<div class="st-pair"><label>标题<input id="stTitle"></label><label>演出<select id="stStyle"><option value="radio">随行通话</option><option value="portrait">立绘</option><option value="message">电脑消息</option></select></label></div>
<label>台词 · 每行一句，角色与正文用 ｜ 隔开<textarea rows="8" id="stLines"></textarea></label>
<div class="st-pair"><label>下一节点<select id="stNext"></select></label><label>等待操作<input list="stWaitKeys" id="stWait" placeholder="留空直接继续"></label><label>等待时的提示<input id="stGuide"></label><label>高亮目标<input id="stFocus" placeholder="laptop / main_door"></label><label>每秒字数<input id="stSpeed" type="number" min="0" placeholder="继承默认值"></label><label>自动翻页秒数<input id="stAuto" type="number" min="0" step="0.1" placeholder="0 为手动"></label></div>
<datalist id="stWaitKeys"></datalist>
<details><summary>选项和条件跳转</summary><div id="stOptions"></div><div class="st-row"><button data-do="choice">添加选项</button><button data-do="branch">添加条件跳转</button></div><small>第一条满足全部条件的跳转生效，其他情况走下一节点。</small></details>
<details><summary>高级字段 · 命名、动作、逐句覆盖</summary><textarea id="stMore" rows="9"></textarea></details>
</div>
<div><div class="st-bubble"><strong></strong><span></span></div><div class="st-row"><button data-do="prev">上一句</button><button data-do="next">下一句</button><span id="stCount"></span></div>
<div id="stEdges" class="st-row"></div>
<details><summary>本句单独调整</summary><div id="stPose" class="st-pair"></div><button data-do="inherit">恢复本句默认值</button></details><br>
<strong>触发入口</strong><p class="st-small">每个入口独立检查。条件用英文逗号分隔。没有入口的节点由上游跳转。</p>
<div id="stEvents"></div><button data-do="entry">添加入口</button>
<details><summary>条件试算</summary><label>假设已满足的条件<input id="stFlags" placeholder="independent,eligible"></label><div id="stResult" class="st-small"></div></details>
</div></div>`
  document.body.append(dialog)
  const q = sel => dialog.querySelector(sel)
  const inputs = ['Title','Style','Lines','Next','Wait','Guide','Focus','Speed','Auto','More']
  const field = name => q('#st'+name)
  const msg = value => {q('.st-msg').textContent=value}
  const split = s => s.split(/[,，]/).map(v=>v.trim()).filter(Boolean)
  let book,revision,base,id,line,undo=[],redo=[],dirty=false
  function button(text,fn){
    const el=document.createElement('button')
    el.type='button'; el.textContent=text; el.onclick=fn
    return el
  }
  function snapshot(){return JSON.stringify({book,id})}
  function history(stack,other){
    if(!stack.length)return
    other.push(snapshot())
    const restore=JSON.parse(stack.pop())
    book=restore.book;id=restore.id;dirty=true;render()
  }
  function checkpoint(){
    const s=snapshot()
    if(undo.at(-1)!==s)undo.push(s)
    if(undo.length>80)undo.shift()
    redo=[];dirty=true;msg('有未保存的修改')
  }
  function list(){
    const el=q('.st-list');el.replaceChildren()
    const search=field('Search').value.toLowerCase()
    for(const [key,n] of Object.entries(book.nodes)){
      if(![key,n.title,...n.lines].join(' ').toLowerCase().includes(search))continue
      const b=button(key+'  '+n.title,()=>go(key))
      b.classList.toggle('active',id===key);el.append(b)
    }
  }
  function go(key){if(apply()){id=key;render()}}
  function preview(){
    const lines=field('Lines').value.split(/\r?\n/)
    line=Math.max(0,Math.min(line,lines.length-1))
    const [speaker,...text]=lines[line].split('｜')
    q('.st-bubble strong').textContent=speaker
    q('.st-bubble span').textContent=text.join('｜')
    pose()
    field('Count').textContent=(line+1)+' / '+lines.length
  }
  function modify(fn,refresh=false){
    let obj
    try{obj=JSON.parse(field('More').value||'{}')}catch{msg('请先修正高级字段');return}
    fn(obj)
    field('More').value=JSON.stringify(obj,null,2)
    dirty=true
    if(apply()){links();if(refresh){pose();options()}}
  }
  function pose(){
    const box=field('Pose');box.replaceChildren()
    const ov=book.nodes[id].overrides?.[line]||{}
    for(const [key,title] of [['font_size','字号'],['speed','每秒字数'],['auto','自动翻页秒数'],['scale','立绘倍率'],['portrait_x','立绘 X'],['portrait_y','立绘 Y'],['flip','水平翻转'],['pause','暂停操作与计时']]){
      const label=document.createElement('label')
      label.textContent=title
      const toggle=['flip','pause'].includes(key)
      const x=document.createElement(toggle?'select':'input')
      if(toggle)for(const [name,v] of [['继承',''],['开','true'],['关','false']])x.add(new Option(name,v))
      else{x.type='number';x.step='any';x.placeholder='继承'}
      x.value=ov[key]??''
      x.oninput=()=>modify(n=>{
        n.overrides??={}
        const dst=n.overrides[line]??={}
        if(x.value==='')delete dst[key]
        else dst[key]=toggle?x.value==='true':Number(x.value)
        if(!Object.keys(dst).length)delete n.overrides[line]
        if(!Object.keys(n.overrides).length)delete n.overrides
      })
      label.append(x);box.append(label)
    }
  }
  function options(){
    const box=field('Options');box.replaceChildren()
    for(const group of ['choices','branches']){
      for(const [index,opt] of (book.nodes[id][group]||[]).entries()){
        const pair=document.createElement('div');pair.className='st-pair'
        const label=document.createElement('label')
        label.textContent=group==='choices'?'选项文字':'全部满足'
        const x=document.createElement('input');x.value=group==='choices'?opt.label:(opt.all||[]).join(',')
        x.oninput=()=>modify(n=>{
          if(group==='choices')n[group][index].label=x.value
          else n[group][index].all=split(x.value)
        })
        label.append(x);pair.append(label)
        const dst=document.createElement('label')
        dst.textContent='去往'
        const y=document.createElement('select')
        for(const [k,n] of Object.entries(book.nodes))y.add(new Option(k+' '+n.title,k))
        y.value=opt.next
        y.onchange=()=>modify(n=>n[group][index].next=y.value)
        dst.append(y);pair.append(dst)
        box.append(pair,button('删除这条跳转',()=>modify(n=>{
          n[group].splice(index,1);if(!n[group].length)delete n[group]
        },true)))
      }
    }
  }
  function edge(group){
    const next=field('Next').value||id
    modify(n=>{
      n[group]??=[]
      n[group].push(group==='choices'?{label:'新选项',next}:{all:[],next})
    },true)
  }
  function links(){
    const target=field('Edges');target.replaceChildren()
    const n=book.nodes[id]
    for(const edge of [...(n.choices||[]),...(n.branches||[]),{next:n.next}]){
      if(edge.next && book.nodes[edge.next])target.append(button((edge.label||'继续')+' → '+edge.next,()=>go(edge.next)))
    }
  }
  function trial(){
    const flags=split(field('Flags').value)
    const results=book.events.filter(e=>e.id===id).map(e=>{
      const need=(e.all||[]).filter(f=>!flags.includes(f))
      const exclude=(e.none||[]).filter(f=>flags.includes(f))
      if(e.any?.length&&!e.any.some(f=>flags.includes(f)))need.push(e.any.join(' 或 '))
      return e.trigger+' '+(need.length?'缺少 '+need.join('、'):exclude.length?'排除 '+exclude.join('、'):'条件组通过')
    })
    field('Result').textContent=results.join(' / ')+' · 仅检查条件组，次数、时间和站点实况用游戏 F8 查看。'
  }
  function events(){
    const box=field('Events');box.replaceChildren()
    for(const rule of book.events.filter(e=>e.id===id)){
      const wrap=document.createElement('div');wrap.className='st-pair'
      for(const [k,title,type] of [['trigger','触发时机'],['priority','优先级','number'],['all','全部满足','list'],['none','排除','list'],['any','任一满足','list'],['seconds','地表秒数','number'],['cooldown_days','冷却天数','number'],['once','仅一次','bool'],['enabled','启用','bool'],['also','其他入口','list']]){
        const label=document.createElement('label');label.textContent=title
        const x=document.createElement(type==='bool'?'select':'input')
        if(type==='bool'){x.add(new Option('是','1'));x.add(new Option('否','0'));x.value=(rule[k]??(k==='enabled'))?'1':'0'}
        else{x.type=type==='number'?'number':'text';x.value=rule[k]??''}
        x.oninput=()=>{
          checkpoint()
          if(x.value===''&&k!=='trigger'&&k!=='priority')delete rule[k]
          else rule[k]=type==='number'?Number(x.value):type==='bool'?x.value==='1':type==='list'?split(x.value):x.value.trim()
          trial()
        }
        label.append(x);wrap.append(label)
      }
      box.append(wrap,button('移除此入口',()=>{checkpoint();book.events.splice(book.events.indexOf(rule),1);events()}))
    }
    trial()
  }
  function apply(){
    if(!dirty)return true
    const n=book.nodes[id]
    try{
      const more=JSON.parse(field('More').value||'{}')
      if(!more||Array.isArray(more)||typeof more!=='object')throw Error('高级字段需要对象')
      const value={...more,title:field('Title').value,style:field('Style').value,lines:field('Lines').value.split(/\r?\n/).filter(v=>v.trim())}
      for(const name of ['Next','Wait','Guide','Focus','Speed','Auto']){
        const v=field(name).value.trim()
        if(v)value[name.toLowerCase()]=['Speed','Auto'].includes(name)?Number(v):v
      }
      const ordered=obj=>JSON.stringify(Object.keys(obj).sort().map(key=>[key,obj[key]]))
      if(ordered(value)!==ordered(n)){
        checkpoint();book.nodes[id]=value
      }
      return true
    }catch(e){msg('检查高级字段 · '+e.message);return false}
  }
  function render(){
    line=0
    const n=book.nodes[id],more={...n}
    const target=field('Next');target.replaceChildren(new Option('本段结束',''))
    for(const [key,v] of Object.entries(book.nodes))target.add(new Option(key+' '+v.title,key))
    for(const name of inputs.slice(0,-1)){
      const key=name.toLowerCase()
      field(name).value=name==='Lines'?n.lines.join('\n'):n[key]??''
      delete more[key]
    }
    field('More').value=JSON.stringify(more,null,2)
    msg(id+' · '+n.title+(dirty?'  ·  未保存':''))
    list();events();links();preview();options()
  }
  function create(copy){
    if(!apply())return
    let i=1
    while(book.nodes['new_'+i])i++
    checkpoint()
    const key='new_'+i
    book.nodes[key]=copy?JSON.parse(JSON.stringify(book.nodes[id])):{title:'新对话',style:'radio',lines:['小A｜……']}
    id=key;field('Search').value='';render()
  }
  async function save(){
    if(!apply())return
    const data=JSON.parse(JSON.stringify(book))
    try{
      const result=await api('/api/dialogue',{definition:data,revision})
      revision=result.revision;base=JSON.stringify(data)
      dirty=base!==JSON.stringify(book)
      msg(dirty?'有后续修改待保存':'已保存 · 重新进入游戏后生效')
    }catch(e){msg(e.message)}
  }
  function close(){
    if(!dirty||confirm('放弃本次未保存的剧情修改？'))dialog.close()
  }
  window.StoryEditor={canClose:()=>{
    if(dialog.open)close()
    return !dialog.open
  }}
  document.getElementById('saveAll')?.addEventListener('click',event=>{
    if(dialog.open){event.stopImmediatePropagation();save()}
  },true)
  const handlers={choice:()=>edge('choices'),branch:()=>edge('branches'),inherit:()=>modify(n=>{if(n.overrides)delete n.overrides[line]},true),new:()=>create(false),copy:()=>create(true),prev:()=>{line--;preview()},next:()=>{line++;preview()},entry:()=>{checkpoint();book.events.push({id,trigger:'cabin',priority:40,once:true});events()},undo:()=>history(undo,redo),redo:()=>history(redo,undo),close,save}
  dialog.querySelectorAll('[data-do]').forEach(b=>b.onclick=handlers[b.dataset.do])
  field('Search').oninput=list;field('Flags').oninput=trial
  inputs.forEach(name=>field(name).oninput=()=>{
    dirty=true;msg('有未保存的修改')
    if(name==='Lines')preview()
    if(apply()){links();if(name==='Title')list()}
  })
  dialog.oncancel=e=>{e.preventDefault();close()}
  dialog.onkeydown=e=>{
    if(e.ctrlKey&&e.key==='s'){e.preventDefault();e.stopPropagation();save()}
  }
  window.addEventListener('beforeunload',e=>{if(dialog.open&&dirty){e.preventDefault();e.returnValue=''}})
  document.getElementById('storyEditorBtn').onclick=async()=>{
    try{
      const result=await api('/api/dialogue')
      book=result.definition;revision=result.revision;base=JSON.stringify(book)
      dirty=false;undo=[];redo=[];id=Object.keys(book.nodes)[0]
      field('Search').value='';field('WaitKeys').replaceChildren()
      for(const k of new Set(Object.values(book.nodes).map(n=>n.wait).filter(Boolean)))field('WaitKeys').append(new Option(k,k))
      render();dialog.showModal()
    }catch(e){document.getElementById('status').textContent=e.message}
  }
})()
