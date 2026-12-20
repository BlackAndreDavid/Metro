// Reuse the desktop editor's project, HTTP token and atomic file writer.
(() => {
  const page = $('storyEditor')
  const slots=['npc','portrait']
  const stageMarkup=handles=>`<div class="st-stage">
    ${slots.map(side=>`<span class="st-art" data-slot="${side}" hidden><img alt=""></span>`).join('')}
    <img class="st-frame" alt="" src="/asset?path=res://assets/textures/ui_gameover/card_bg.png">
    <span class="st-name"></span><span class="st-words"></span><span class="st-skip">跳过剧情</span>
    ${handles?`
      ${slots.map(side=>`<span class="st-handle" data-part="${side}" title="拖动立绘"></span>
        <span class="st-grip" data-part="${side}_scale" title="左右拖动，等比缩放"></span>`).join('')}
      <span class="st-handle" data-part="box" title="拖动对白框"></span>
      <span class="st-handle" data-part="text" title="拖动字幕"></span>`:''}
  </div>`
  page.innerHTML = `<style>
#storyEditor{grid-template-columns:minmax(0,1fr);grid-template-rows:auto minmax(0,1fr);height:max(400px,calc(100dvh - var(--editor-header-height,72px) - 80px));color:#edeaf6;background:#211d30}
#storyEditor .st-head{display:flex;gap:8px;align-items:center;padding:10px 14px;background:#302942;flex-wrap:wrap}
#storyEditor .st-msg{color:#ffda98;font-size:13px;margin-left:auto}
#storyEditor .st-columns{display:grid;min-height:0;grid-template-columns:minmax(155px,18%) minmax(0,1fr) minmax(260px,32%)}
#storyEditor .st-columns>div{min-width:0;overflow:auto;padding:12px;border-right:1px solid #51475e}
#storyEditor .st-columns>div:last-child{border-right:0}
#storyEditor .st-list button{display:block;text-align:left;width:100%;margin:5px 0}
#storyEditor .st-list button.active{border-color:#f4cf8c;color:#ffda98;background:#493e5e}
#storyEditor .st-list details>summary{padding:6px 0}
#storyEditor .st-list .st-segment{font-size:.92em;padding-left:12px}
#storyEditor .st-pair{display:grid;grid-template-columns:1fr 1fr;gap:10px}
#storyEditor label{display:block;min-width:0;margin:10px 0;color:#cac1db}
#storyEditor :is(input,select,textarea){display:block;width:100%;margin-top:5px}
#storyEditor textarea{line-height:1.6;resize:vertical;white-space:pre-wrap}
#storyEditor .st-line-card{display:grid;grid-template-columns:30px auto minmax(0,1fr) auto;align-items:start;gap:4px;margin:3px 0;padding:3px;border:1px solid transparent;border-radius:5px}
#storyEditor .st-line-card:is(.active,:focus-within){border-color:#8b7556}
#storyEditor .st-line-card :is(select,textarea,button){min-width:0;min-height:28px;margin:0;padding:3px 5px;font-size:13px;line-height:20px}
#storyEditor .st-line-card select{width:72px;min-width:38px;max-width:76px}
@supports(field-sizing:content){#storyEditor .st-line-card select{width:auto;field-sizing:content}}
#storyEditor .st-line-card textarea{height:28px;font-family:inherit}
#storyEditor .st-line-card .st-line-actions{display:flex;gap:2px}
#storyEditor .st-line-card button{min-width:24px;padding-inline:3px}
#storyEditor .st-line-card.active .st-line-number{color:#ffda98;background:#493e5e}
#storyEditor #stLayout{margin-top:16px}
#storyEditor .st-row{display:flex;gap:8px;flex-wrap:wrap;margin:12px 0}
#storyEditor summary{cursor:pointer;color:#ffda98}
#storyEditor .st-small{font-size:13px;color:#bcb1ce;line-height:1.6}
#storyEditor .st-stage{position:relative;aspect-ratio:16/9;container-type:inline-size;overflow:hidden;background:#151020}
#storyEditor #stPlayback .st-stage{background:linear-gradient(#17153166,#17153166),url('/asset?path=res://assets/textures/ui_carriage/carriage_base.png') center/cover}
#storyEditor .st-stage[data-style="radio"]{background-image:url('/asset?path=res://assets/textures/ui_carriage/carriage_base.png')}
#storyEditor .st-stage[data-style="radio"] .st-words,#storyEditor .st-stage[data-style="message"] .st-words{background:#201e35ed;border-left:.4cqw solid #ffd684;padding:1.5cqw 3.7cqw;color:#eee;display:grid;align-items:center}
#storyEditor .st-stage[data-player="true"] .st-words{color:#ffdf54}
#storyEditor .st-stage :is(img,span){position:absolute;box-sizing:border-box;user-select:none}
#storyEditor .st-stage [hidden]{display:none}
#storyEditor .st-stage img{pointer-events:none}
#storyEditor .st-stage .st-art{overflow:visible;pointer-events:none}
#storyEditor .st-stage .st-art img{top:0;left:0;max-width:none;max-height:none}
#storyEditor .st-stage .st-art.listening{filter:brightness(.7)}
#storyEditor .st-stage .st-name{background:url('/asset?path=res://assets/textures/ui_shop/namebox_shop.png') center/100% 100%;color:#f4eef7;display:grid;place-items:center;font-size:1.56cqw;z-index:2}
#storyEditor .st-stage .st-name[hidden]{display:none}
#storyEditor .st-stage .st-words{color:#302b44;white-space:pre-wrap;font-size:2.58cqw;line-height:1.2}
#storyEditor .st-stage .st-skip{display:grid;place-items:center;clip-path:polygon(12% 0,100% 0,88% 100%,0 100%);background:#211c2b;color:#fff;font-size:1.33cqw;z-index:2}
#storyEditor .st-stage .st-skip[hidden]{display:none}
#storyEditor .st-stage .st-handle{border:1px dashed #ffda98;z-index:3;cursor:move;touch-action:none}
#storyEditor .st-stage .st-grip{width:14px;height:14px;transform:translate(-50%,-50%);border:2px solid #332b43;background:#ffda98;border-radius:3px;cursor:ew-resize;z-index:4;touch-action:none}
#storyEditor #stScales[hidden]{display:none}
@media(max-width:900px){
  #storyEditor{height:auto}
  #storyEditor .st-columns{grid-template-columns:minmax(140px,24%) minmax(0,1fr)}
  #storyEditor .st-columns>div:last-child{grid-column:2;border-top:1px solid #51475e}
  #storyEditor .st-columns>div:first-child{grid-row:span 2}
}
@media(max-width:560px){
  #storyEditor .st-columns{grid-template-columns:minmax(0,1fr)}
  #storyEditor .st-columns>div:first-child{grid-row:auto;max-height:24vh}
  #storyEditor .st-columns>div:last-child{grid-column:1}
}
</style>
<div class="st-head"><button data-do="act">新建幕</button><button data-do="new">新建对话段</button><button data-do="copy">复制对话段</button><button data-do="characters">角色</button><button data-do="layout">对白布局</button><button data-do="undo">撤销</button><button data-do="redo">重做</button><span class="st-msg" role="status"></span></div>
<div class="st-columns">
<div><input id="stSearch" placeholder="搜幕、对话段或台词"><div class="st-list"></div></div>
<div>
<div class="st-pair"><label>标题<input id="stTitle"></label><label>演出<select id="stStyle"><option value="radio">随行通话</option><option value="portrait">立绘</option><option value="message">电脑消息</option></select></label></div>
<div id="stLines"></div><button type="button" data-do="add-line">添加一句</button>
<details id="stCharacters"><summary>角色目录</summary>
<div class="st-pair"><label>角色<select id="stCast"></select></label><label>显示名<input id="stCastName"></label></div>
<label>默认立绘 PNG 路径<input id="stCastPortrait" placeholder="res://assets/…"></label>
<label>导入立绘 PNG<input id="stPortraitUpload" type="file" accept="image/png"></label>
<button type="button" data-do="add-character">新增角色</button>
<div class="st-pair"><label>立绘动画<select id="stAnimation"></select></label><button type="button" data-do="add-animation">添加动画</button></div>
<div id="stAnimationForm" hidden>
<label>循环帧率<input id="stAnimationFps" type="number" min="0.5" max="60" step="0.5"></label>
<label>帧图片路径 · 按播放顺序每行一张<textarea id="stAnimationFrames" rows="3"></textarea></label>
<label>追加动画帧 PNG<input id="stFrameUpload" type="file" accept="image/png" multiple></label>
<button type="button" data-do="default-animation">设为角色默认动画</button>
<button type="button" data-do="clear-animation">使用静态立绘</button>
</div></details>
<details id="stLayout"><summary>调节对白布局</summary>
<label>对白布局<select id="stLayoutMode"><option value="with_portrait">有立绘</option><option value="without_portrait">无立绘</option></select></label>
${stageMarkup(true)}
<div class="st-pair" id="stScales">
<label>NPC 倍率<input id="stNpcScale" type="number" min="0.1" max="3" step="0.01"></label>
<label>主角倍率<input id="stPlayerScale" type="number" min="0.1" max="3" step="0.01"></label>
</div>
<label>对白框不透明度<input id="stOpacity" type="range" min="0" max="1" step="0.01"></label></details>
<div class="st-pair"><label>下一对话段<select id="stNext"></select></label><label>等待操作<input list="stWaitKeys" id="stWait" placeholder="留空直接继续"></label><label>等待时的提示<input id="stGuide"></label><label>高亮目标<input id="stFocus" placeholder="laptop / main_door"></label><label>每秒字数<input id="stSpeed" type="number" min="0" placeholder="继承默认值"></label><label>自动翻页秒数<input id="stAuto" type="number" min="0" step="0.1" placeholder="0 为手动"></label></div>
<datalist id="stWaitKeys"></datalist>
<details><summary>选项和条件跳转</summary><div id="stOptions"></div><div class="st-row"><button data-do="choice">添加选项</button><button data-do="branch">添加条件跳转</button></div><small>第一条满足全部条件的跳转生效，其他情况走下一节点。</small></details>
<details><summary>高级字段 · 命名与动作</summary><textarea id="stMore" rows="9"></textarea></details>
</div>
<div><strong>实机预览</strong>
<div id="stPlayback">${stageMarkup(false)}</div>
<div class="st-row"><button data-do="play">从头播放</button><button data-do="prev">上一句</button><button data-do="next">下一句</button><span id="stCount"></span></div>
<button data-do="godot-preview">在 Godot 中播放</button>
<div id="stEdges" class="st-row"></div>
<details><summary>本句单独调整</summary><div id="stPose" class="st-pair"></div><button data-do="inherit">恢复本句默认值</button></details><br>
<strong id="stActTitle"></strong><p class="st-small">幕按事件触发，段按选项和条件跳转。条件用逗号分隔。</p>
<div id="stEvents"></div><button data-do="entry">添加入口</button>
<details><summary>条件试算</summary><label>假设已满足的条件<input id="stFlags" placeholder="independent,eligible"></label><div id="stResult" class="st-small"></div></details>
</div></div>`
  const q = sel => page.querySelector(sel)
  const inputs = ['Title','Style','Next','Wait','Guide','Focus','Speed','Auto','More']
  const field = name => q('#st'+name)
  const msg = value => {q('.st-msg').textContent=value}
  const split = s => s.split(/[,，]/).map(v=>v.trim()).filter(Boolean)
  let book,revision,id,act,line,layoutDefaults,dirty=false,invalidDraft=''
  let stageLayout,stageMode,stageOptions,drag,typing,portraitPlayback,playbackText='',shownCharacters=0
  const stage=q('#stLayout .st-stage'),playback=q('#stPlayback .st-stage')
  const scaleFields={portrait:field('PlayerScale'),npc:field('NpcScale')}
  const portraitAsset='/asset?path='
  function button(text,fn){
    const el=document.createElement('button')
    el.type='button'; el.textContent=text; el.onclick=fn
    return el
  }
  function checkpoint(){
    dirty=true;msg('有未保存的修改')
    const input=document.activeElement
    queueMicrotask(()=>EditSession.refresh(input))
  }
  function list(){
    const el=q('.st-list');el.replaceChildren()
    const search=field('Search').value.toLowerCase()
    const roots=actRoots(),assigned=new Set()
    const groups=roots.map(root=>{
      const segments=actSegments(root,roots)
      for(const key of segments)assigned.add(key)
      return [root,segments]
    })
    groups.push(['',Object.keys(book.nodes).filter(key=>!assigned.has(key))])
    for(const [root,segments] of groups){
      const name=root?root+' · '+book.nodes[root].title:'待接入的对话段'
      const shown=segments.filter(key=>{
        const n=book.nodes[key]
        return [name,key,n.title,...n.lines.flatMap(value=>[value.text,book.characters[value.character]?.name])].join(' ').toLowerCase().includes(search)
      })
      if(!shown.length)continue
      const group=document.createElement('details')
      group.dataset.act=root
      group.open=Boolean(search)||act===root
      const title=document.createElement('summary')
      title.textContent=name
      group.append(title)
      for(const key of shown){
        const n=book.nodes[key]
        const route=n.choices?.length?' · '+n.choices.length+' 个选项':n.branches?.length?' · 条件分支':''
        const b=button(key+' · '+n.title+' · '+n.lines.length+' 句'+route,()=>go(key,root))
        b.className='st-segment'
        b.classList.toggle('active',id===key&&act===root)
        group.append(b)
      }
      el.append(group)
    }
  }
  function actRoots(){
    return [...new Set(book.events.map(e=>e.id))]
  }
  function actSegments(root,roots){
    const visited=new Set()
    function visit(key){
      if(!Object.hasOwn(book.nodes,key)||visited.has(key)||(key!==root&&roots.includes(key)))return
      visited.add(key)
      const n=book.nodes[key]
      visit(n.next)
      for(const edge of [...(n.choices||[]),...(n.branches||[])])visit(edge.next)
    }
    visit(root)
    return [...visited]
  }
  function actFor(key){
    const roots=actRoots()
    if(roots.includes(key))return key
    if(act&&actSegments(act,roots).includes(key))return act
    return roots.find(root=>actSegments(root,roots).includes(key))||''
  }
  function go(key,root){if(apply()){id=key;act=root??actFor(key);render()}}
  function displayName(value){
    return value.replaceAll('{钼钼}','钼钼').replaceAll('{阿锈}','阿锈').replaceAll('{站点}','四平路')
  }
  function partnerId(node,index){
    const isNpc=key=>key&&!['player','system','narrator'].includes(key)
    for(let i=index;i>=0;i--)if(isNpc(node.lines[i].character))return node.lines[i].character
    return node.partner??node.lines.slice(index+1).find(s=>isNpc(s.character))?.character
  }
  function restingPortrait(id){
    const actor=book.characters[id]
    return actor?.animations?.[actor.default_animation]?.frames?.[0]||actor?.portrait
  }
  function preview(animate=false){
    clearInterval(typing)
    clearInterval(portraitPlayback)
    const node=book.nodes[id],lines=node.lines
    line=Math.max(0,Math.min(line,lines.length-1))
    const sentence=lines[line], character=book.characters[sentence.character]
    const narrator=sentence.character==='narrator'
    const name=narrator?'':displayName(character.name)
    const text=displayName(sentence.text)
    const options={...node,texture:node.texture??character.portrait,...sentence.presentation}
    const animation=character.animations?.[options.animation??character.default_animation]
    if(animation?.frames.length)options.texture=animation.frames[0]
    const partner=partnerId(node,line)
    options.speaking=sentence.character==='player'?'portrait':sentence.character===partner?'npc':''
    options.portrait=restingPortrait('player')
    options.npc=restingPortrait(partner)
    const hasArt=!narrator&&(options.show_portrait??(sentence.character==='system'?Boolean(partner):Boolean(options.texture)))
    const mode=hasArt?'with_portrait':'without_portrait'
    stageMode=field('LayoutMode').value
    stageLayout=layoutFor(node,stageMode)
    stageOptions=options
    field('Scales').hidden=stageMode!=='with_portrait'
    renderStage(stage,'portrait',stageMode,stageLayout,stageOptions,name,text)
    field('Opacity').value=stageLayout.opacity
    playback.dataset.player=String(sentence.character==='player'&&node.style!=='portrait')
    renderStage(playback,node.style,mode,layoutFor(node,mode),options,name,'')
    if(node.style==='portrait'&&hasArt&&animation?.frames.length>1){
      let frame=0
      portraitPlayback=setInterval(()=>{
        frame=(frame+1)%animation.frames.length
        renderStage(playback,node.style,mode,layoutFor(node,mode),{...options,texture:animation.frames[frame]},name)
      },1000/animation.fps)
    }
    playbackText=text
    shownCharacters=0
    const speed=options.speed??book.charactersPerSecond
    if(animate&&speed>0&&text){
      typing=setInterval(()=>{
        if(++shownCharacters>=text.length)clearInterval(typing)
        playback.querySelector('.st-words').textContent=text.slice(0,shownCharacters)
      },1000/speed)
    }else finishPlayback()
    pose()
    field('Count').textContent=(line+1)+' / '+lines.length
    for(const [index,card] of [...field('Lines').children].entries())card.classList.toggle('active',index===line)
  }
  function finishPlayback(){
    clearInterval(typing)
    shownCharacters=playbackText.length
    playback.querySelector('.st-words').textContent=playbackText
  }
  function nextPlayback(){
    if(shownCharacters<playbackText.length){finishPlayback();return}
    if(line+1<book.nodes[id].lines.length){line++;preview(true)}
  }
  function layoutFor(node,mode){
    return {...layoutDefaults[mode],...node.presentation?.[mode]}
  }
  function stageRect(element,x,y,w,h){
    element.style.left=x/12.8+'%';element.style.top=y/7.2+'%'
    element.style.width=w/12.8+'%';element.style.height=h/7.2+'%'
  }
  function paintStage(){
    if(field('Layout').hidden)return
    const sentence=book.nodes[id].lines[line]
    const name=sentence.character==='narrator'?'':displayName(book.characters[sentence.character].name)
    renderStage(stage,'portrait',stageMode,stageLayout,stageOptions,name,displayName(sentence.text))
  }
  function renderPortrait(target,side,mode,layout,options){
    const right=side==='portrait',active=options.speaking===side
    const overrides=active?options:{}
    const texture=active?options.texture:options[side]
    const art=target.querySelector('[data-slot="'+side+'"]'),img=art.firstElementChild
    const handle=target.querySelector('[data-part="'+side+'"]')
    const grip=target.querySelector('[data-part="'+side+'_scale"]')
    art.hidden=mode!=='with_portrait'||!texture
    if(handle){
      const input=scaleFields[side]
      if(document.activeElement!==input)input.value=layout[side+'_scale']
      input.disabled=art.hidden
      handle.hidden=art.hidden||overrides.portrait_x!==undefined||overrides.portrait_y!==undefined
      grip.hidden=art.hidden
    }
    if(art.hidden){img.onload=null;return}
    const url=portraitAsset+encodeURIComponent(texture)
    img.onload=()=>renderPortrait(target,side,mode,layout,options)
    if(img.getAttribute('src')!==url)img.src=url
    art.classList.toggle('listening',!active)
    art.style.transform=overrides.flip?'scaleX(-1)':''
    const {portrait_width,portrait_height,portrait_regions}=layoutDefaults
    const [sw,sh]=portrait_regions[texture]??[img.naturalWidth,img.naturalHeight]
    if(!(sw&&sh))return
    const scale=layout[side+'_scale']*(overrides.scale??1)
    const fit=Math.min(portrait_width/sw,portrait_height/sh)*scale
    const w=sw*fit,h=sh*fit
    const x=overrides.portrait_x!==undefined?overrides.portrait_x+(portrait_width*scale-w)/2:
      right?layout.portrait_x+portrait_width-w:layout.npc_x
    const y=overrides.portrait_y??layout[side+'_y']
    img.style.width=(img.naturalWidth||sw)/sw*100+'%'
    img.style.height=(img.naturalHeight||sh)/sh*100+'%'
    stageRect(art,x,y,w,h)
    if(handle){
      stageRect(handle,x,y,w,h)
      grip.style.left=Math.max(14,Math.min(1266,right?x:x+w))/12.8+'%'
      grip.style.top=Math.max(16,Math.min(704,y+Math.min(h/2,120)))/7.2+'%'
    }
  }
  function renderStage(target,style,mode,layout,options,name,text){
    const find=selector=>target.querySelector(selector)
    target.dataset.style=style
    const frame=find('.st-frame'),words=find('.st-words'),nameplate=find('.st-name')
    const skip=find('.st-skip')
    const isPortrait=style==='portrait'
    frame.hidden=skip.hidden=!isPortrait
    nameplate.textContent=name
    nameplate.hidden=!name
    if(text!==undefined)words.textContent=text
    if(!isPortrait){
      for(const art of target.querySelectorAll('.st-art')){art.hidden=true;art.firstElementChild.onload=null}
      const x=style==='message'?275:514,y=style==='message'?270:262
      stageRect(words,x,y,730,168)
      words.style.fontSize=(options.font_size??27)/12.8+'cqw'
      stageRect(nameplate,x+9,y-49,193,59)
      return
    }
    const {width,height}=layoutDefaults
    const {x,y,text_x,text_y,opacity}=layout
    stageRect(frame,x,y,width,height)
    frame.style.opacity=opacity
    stageRect(words,x+text_x,y+text_y,width-text_x-216,height-text_y-24)
    words.style.fontSize=(options.font_size??24)/12.8+'cqw'
    stageRect(nameplate,x+text_x,y-42,168,36)
    stageRect(skip,x+710,y+154,215,45)
    if(target===stage){
      stageRect(find('[data-part="box"]'),x,y,width,height)
      stageRect(find('[data-part="text"]'),x+text_x,y+text_y,width-text_x-216,height-text_y-24)
    }
    for(const side of slots)renderPortrait(target,side,mode,layout,options)
  }
  function saveStage(values){
    modify(node=>{
      node.presentation??={}
      node.presentation[stageMode]={...node.presentation[stageMode],...values}
    })
    preview()
  }
  playback.onclick=event=>{
    if(event.target.classList.contains('st-skip')){
      line=book.nodes[id].lines.length-1
      preview()
    }else nextPlayback()
  }
  field('LayoutMode').onchange=()=>preview()
  field('Opacity').oninput=()=>{stageLayout.opacity=Number(field('Opacity').value);paintStage()}
  field('Opacity').onchange=()=>saveStage({opacity:Number(field('Opacity').value)})
  for(const [side,input] of Object.entries(scaleFields)){
    const key=side+'_scale'
    input.oninput=()=>{
      if(input.validity.valid&&input.value!=='')saveStage({[key]:input.valueAsNumber})
    }
    input.onchange=()=>{input.value=stageLayout[key]}
  }
  for(const handle of stage.querySelectorAll('[data-part]')){
    handle.onpointerdown=e=>{
      if(e.button!==0)return
      e.preventDefault()
      if(Object.values(scaleFields).includes(document.activeElement))document.activeElement.blur()
      handle.setPointerCapture(e.pointerId)
      const side=handle.dataset.part.split('_')[0]
      const art=stage.querySelector('[data-slot="'+side+'"]')
      const bounds=art?.getBoundingClientRect(),origin=stage.getBoundingClientRect()
      drag={x:e.clientX,y:e.clientY,layout:{...stageLayout},values:null,side}
      if(bounds){
        drag.width=bounds.width*1280/origin.width
        drag.left=(bounds.left-origin.left)*1280/origin.width
        drag.top=(bounds.top-origin.top)*720/origin.height
        drag.height=bounds.height*720/origin.height
      }
    }
    handle.onpointermove=e=>{
      if(!drag)return
      const dx=(e.clientX-drag.x)*1280/stage.clientWidth,dy=(e.clientY-drag.y)*720/stage.clientHeight
      const {width,height}=layoutDefaults
      const clamp=(v,min,max)=>Math.round(Math.max(min,Math.min(max,v)))
      const start=drag.layout
      switch(handle.dataset.part){
        case 'box':drag.values={x:clamp(start.x+dx,0,1280-width),y:clamp(start.y+dy,42,720-height)};break
        case 'text':drag.values={text_x:clamp(start.text_x+dx,0,width-216-70),text_y:clamp(start.text_y+dy,0,height-65)};break
        case 'portrait':
        case 'npc':{
          const x=drag.side+'_x',y=drag.side+'_y'
          drag.values={
            [x]:start[x]+clamp(dx,32-drag.left-drag.width,1248-drag.left),
            [y]:start[y]+clamp(dy,32-drag.top-drag.height,688-drag.top)
          }
          break
        }
        case 'portrait_scale':
        case 'npc_scale':{
          const key=handle.dataset.part,delta=drag.side==='portrait'?-dx:dx
          drag.values={[key]:clamp(start[key]*(1+delta/Math.max(1,drag.width))*100,10,300)/100}
          break
        }
      }
      Object.assign(stageLayout,drag.values)
      paintStage()
    }
    handle.onpointerup=()=>{
      const values=drag?.values
      drag=null
      if(values)saveStage(values)
    }
    handle.onpointercancel=()=>{drag=null;preview()}
  }
  function modify(fn,refresh=false){
    let obj
    try{obj=JSON.parse(field('More').value||'{}')}catch{msg('请先修正高级字段');return}
    fn(obj)
    field('More').value=JSON.stringify(obj,null,2)
    dirty=true
    if(apply()){links();if(refresh){pose();options()}}
  }
  function castOptions(select,selected){
    select.replaceChildren(...Object.entries(book.characters).map(([key,actor])=>new Option(actor.name,key)))
    select.value=selected
  }
  function castFields(selected=field('Cast').value||'narrator'){
    if(!Object.hasOwn(book.characters,selected))selected='narrator'
    castOptions(field('Cast'),selected)
    const actor=book.characters[selected]
    field('CastName').value=actor.name
    field('CastPortrait').value=actor.portrait??''
    field('CastName').disabled=field('CastPortrait').disabled=selected==='narrator'
    field('PortraitUpload').disabled=selected==='narrator'
    const animations=actor.animations||{}
    const current=field('Animation').value
    field('Animation').replaceChildren(new Option('选择动画',''),...Object.keys(animations).map(key=>new Option(key+(actor.default_animation===key?' · 默认':''),key)))
    field('Animation').value=Object.hasOwn(animations,current)?current:''
    q('[data-do="add-animation"]').disabled=selected==='narrator'
    animationFields()
  }
  function activeAnimation(){
    return book.characters[field('Cast').value].animations?.[field('Animation').value]
  }
  function animationFields(){
    const animation=activeAnimation()
    field('AnimationForm').hidden=!animation
    if(!animation)return
    field('AnimationFps').value=animation.fps
    field('AnimationFrames').value=animation.frames.join('\n')
  }
  function addAnimation(){
    const actor=book.characters[field('Cast').value]
    const name=prompt('输入动画 ID，例如 idle（英文、数字、横线或下划线）','idle')
    if(!name)return
    if(!/^[a-z][a-z0-9_-]{0,63}$/.test(name)||name==='none'||Object.hasOwn(actor.animations||{},name)){
      msg('动画 ID 无效或已存在');return
    }
    checkpoint()
    actor.animations??={}
    actor.animations[name]={fps:6,frames:actor.portrait?[actor.portrait]:[]}
    castFields()
    field('Animation').value=name
    animationFields()
  }
  function setDefaultAnimation(value){
    checkpoint()
    book.characters[field('Cast').value].default_animation=value
    castFields()
    preview()
  }
  async function uploadFrame(file){
    const data=await new Promise((resolve,reject)=>{
      const reader=new FileReader()
      reader.onload=()=>resolve(reader.result)
      reader.onerror=reject
      reader.readAsDataURL(file)
    })
    const result=await api('/api/content-image',{kind:'characters',id:'portrait_'+crypto.randomUUID(),data})
    return result.texture
  }
  function updateCast(key,value){
    const selected=field('Cast').value
    checkpoint()
    book.characters[selected][key]=value
    castFields(selected)
    renderLines()
    preview()
    list()
  }
  function addCharacter(){
    let next=1
    while(Object.hasOwn(book.characters,'character_'+next))next++
    checkpoint()
    const key='character_'+next
    book.characters[key]={name:'新角色 '+next}
    castFields(key)
    renderLines()
    field('CastName').focus()
    field('CastName').select()
  }
  function updateLine(index,change){
    checkpoint()
    Object.assign(book.nodes[id].lines[index],change)
    line=index
    preview()
  }
  function moveLine(index,destination){
    checkpoint()
    const lines=book.nodes[id].lines
    const [sentence]=lines.splice(index,1)
    if(destination!==null)lines.splice(destination,0,sentence)
    line=destination??Math.min(index,lines.length-1)
    renderLines()
    preview()
    list()
  }
  function addLine(){
    checkpoint()
    const lines=book.nodes[id].lines
    lines.push({character:'narrator',text:''})
    line=lines.length-1
    renderLines()
    preview()
    list()
    field('Lines').lastElementChild.querySelector('textarea').focus()
  }
  function renderLines(){
    const box=field('Lines')
    box.replaceChildren()
    const lines=book.nodes[id].lines
    for(const [index,sentence] of lines.entries()){
      const card=document.createElement('section');card.className='st-line-card'
      const number='第 '+(index+1)+' 句'
      function rowButton(symbol,label,action,disabled=false){
        const control=button(symbol,action)
        control.title=label
        control.setAttribute('aria-label',label)
        control.disabled=disabled
        return control
      }
      const selectLine=rowButton(String(index+1),number,()=>{line=index;preview()})
      selectLine.className='st-line-number'
      const select=document.createElement('select')
      select.setAttribute('aria-label',number+'发言角色')
      castOptions(select,sentence.character)
      select.title=book.characters[sentence.character].name
      select.onchange=()=>{
        const actor=book.characters[select.value], presentation={...sentence.presentation}
        select.title=actor.name
        if(presentation.animation!=='none'&&!Object.hasOwn(actor.animations||{},presentation.animation))delete presentation.animation
        updateLine(index,{character:select.value,presentation})
      }
      const text=document.createElement('textarea');text.rows=1;text.value=sentence.text
      text.setAttribute('aria-label',number+'台词')
      text.oninput=()=>updateLine(index,{text:text.value})
      text.onchange=list
      const actions=document.createElement('div');actions.className='st-line-actions'
      actions.append(
        rowButton('↑','上移',()=>moveLine(index,index-1),index===0),
        rowButton('↓','下移',()=>moveLine(index,index+1),index===lines.length-1),
        rowButton('×','删除',()=>moveLine(index,null),lines.length===1)
      )
      card.append(selectLine,select,text,actions)
      box.append(card)
    }
  }
  function pose(){
    const box=field('Pose');box.replaceChildren()
    const ov=book.nodes[id].lines[line].presentation||{}
    const actor=book.characters[book.nodes[id].lines[line].character]
    const animation=document.createElement('select')
    animation.add(new Option('角色默认动画',''))
    animation.add(new Option('静态立绘','none'))
    for(const name of Object.keys(actor.animations||{}))if(name!=='none')animation.add(new Option(name,name))
    animation.value=ov.animation??''
    animation.onchange=()=>{
      const presentation={...ov}
      if(animation.value)presentation.animation=animation.value
      else delete presentation.animation
      updateLine(line,{presentation})
    }
    const animationLabel=document.createElement('label');animationLabel.textContent='本句动画'
    animationLabel.append(animation);box.append(animationLabel)
    for(const [key,title] of [['font_size','字号'],['speed','每秒字数'],['auto','自动翻页秒数'],['scale','立绘倍率'],['texture','立绘 PNG 路径'],['show_portrait','显示立绘'],['flip','水平翻转'],['pause','暂停操作与计时']]){
      const label=document.createElement('label')
      label.textContent=title
      const toggle=['flip','pause','show_portrait'].includes(key)
      const x=document.createElement(toggle?'select':'input')
      if(toggle)for(const [name,v] of [['继承',''],['开','true'],['关','false']])x.add(new Option(name,v))
      else{x.type=key==='texture'?'text':'number';x.step='any';x.placeholder='继承'}
      x.value=ov[key]??''
      x.onchange=()=>{
        const dst={...ov}
        if(x.value==='')delete dst[key]
        else dst[key]=toggle?x.value==='true':key==='texture'?x.value.trim():Number(x.value)
        updateLine(line,{presentation:dst})
      }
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
        y.onchange=()=>{modify(n=>n[group][index].next=y.value);list()}
        dst.append(y);pair.append(dst)
        box.append(pair,button('新建并接入目标段',()=>create('branch',group,index)),button('删除这条跳转',()=>{
          modify(n=>{
            n[group].splice(index,1);if(!n[group].length)delete n[group]
          },true)
          list()
        }))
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
      if(edge.next && book.nodes[edge.next]){
        const crosses=actRoots().includes(edge.next)&&edge.next!==act
        const title=edge.label||(edge.all?'条件 '+edge.all.join('、'):'继续')
        target.append(button(title+' → '+(crosses?'幕 ':'')+edge.next,()=>go(edge.next)))
      }
    }
  }
  function trial(){
    const flags=split(field('Flags').value)
    const results=book.events.filter(e=>e.id===act).map(e=>{
      const need=(e.all||[]).filter(f=>!flags.includes(f))
      const exclude=(e.none||[]).filter(f=>flags.includes(f))
      if(e.any?.length&&!e.any.some(f=>flags.includes(f)))need.push(e.any.join(' 或 '))
      return e.trigger+' '+(need.length?'缺少 '+need.join('、'):exclude.length?'排除 '+exclude.join('、'):'条件组通过')
    })
    field('Result').textContent=results.join(' / ')+' · 仅检查条件组，次数、时间和站点实况用游戏 F8 查看。'
  }
  function events(){
    const box=field('Events');box.replaceChildren()
    field('ActTitle').textContent=act?'幕的触发入口 · '+act:'待接入的对话段'
    for(const rule of book.events.filter(e=>e.id===act)){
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
      box.append(wrap,button('移除此入口',()=>{
        checkpoint()
        book.events.splice(book.events.indexOf(rule),1)
        act=actFor(id)
        render()
      }))
    }
    trial()
  }
  function apply(){
    if(!dirty)return true
    const n=book.nodes[id]
    try{
      const more=JSON.parse(field('More').value||'{}')
      if(!more||Array.isArray(more)||typeof more!=='object')throw Error('高级字段需要对象')
      const value={...more,title:field('Title').value,style:field('Style').value,lines:n.lines}
      for(const name of ['Next','Wait','Guide','Focus','Speed','Auto']){
        const v=field(name).value.trim()
        if(v)value[name.toLowerCase()]=['Speed','Auto'].includes(name)?Number(v):v
      }
      const ordered=obj=>JSON.stringify(Object.keys(obj).sort().map(key=>[key,obj[key]]))
      if(ordered(value)!==ordered(n)){
        checkpoint();book.nodes[id]=value
      }
      invalidDraft=''
      return true
    }catch(e){invalidDraft='检查高级字段 · '+e.message;msg(invalidDraft);return false}
  }
  function render(cursor){
    invalidDraft=''
    line=cursor?.line??0
    field('LayoutMode').value=cursor?.mode??'with_portrait'
    const n=book.nodes[id],more={...n}
    const target=field('Next');target.replaceChildren(new Option('本段结束',''))
    for(const [key,v] of Object.entries(book.nodes))target.add(new Option(key+' '+v.title,key))
    for(const name of inputs.slice(0,-1)){
      const key=name.toLowerCase()
      field(name).value=n[key]??''
      delete more[key]
    }
    delete more.lines
    field('More').value=JSON.stringify(more,null,2)
    msg((act?'幕 '+act+' / ':'')+id+' · '+n.title+(dirty?'  ·  未保存':''))
    castFields(cursor?.cast)
    if(cursor?.animation){
      field('Animation').value=cursor.animation
      animationFields()
    }
    renderLines()
    list();events();links();preview();options()
  }
  function create(kind,group,index){
    if(!apply())return
    let i=1
    while(book.nodes['new_'+i])i++
    checkpoint()
    const key='new_'+i
    const source=book.nodes[id]
    book.nodes[key]=kind==='copy'?structuredClone(source):{
      title:kind==='act'?'新幕的开场':'新对话段',
      style:kind==='act'?'portrait':source.style,
      lines:[{character:'narrator',text:'……'}]
    }
    if(kind==='act')book.events.push({id:key,trigger:'cabin',priority:40,once:true})
    if(kind==='branch')source[group][index].next=key
    if(kind==='new'&&!source.next&&!source.choices?.length)source.next=key
    goCreated(key)
  }
  function goCreated(key){
    id=key;act=actFor(key);field('Search').value='';render()
  }
  async function load(){
    const result=await api('/api/dialogue')
    revision=result.revision;layoutDefaults=result.layout
    field('Search').value=''
    restore(result.definition)
  }
  function restore(value){
    book=value
    dirty=false
    act=actRoots()[0]||'';id=act||Object.keys(book.nodes)[0]
    field('WaitKeys').replaceChildren()
    for(const key of new Set(Object.values(book.nodes).map(n=>n.wait).filter(Boolean)))field('WaitKeys').append(new Option(key,key))
    render()
  }
  function showCharacters(){
    field('Characters').open=true
    field('Characters').scrollIntoView({block:'nearest'})
  }
  async function godotPreview(){
    if(!apply())return
    try{
      await api('/api/godot',{action:'dialogue-preview',definition:book,node:id,line})
      msg('已在 Godot 打开当前段的预览')
    }catch(error){msg(error.message)}
  }
  window.StoryEditor={
    load,
    restore,
    cursor:()=>({id,act,line,mode:field('LayoutMode').value,cast:field('Cast').value,animation:field('Animation').value}),
    dragging:()=>Boolean(drag),
    restoreEdit(value,cursor,changed){
      book=value;id=cursor.id;act=cursor.act;dirty=changed
      render(cursor)
    },
    showCharacters,
    stopPlayback:()=>{clearInterval(typing);clearInterval(portraitPlayback)},
    data(){
      if(invalidDraft)throw Error(invalidDraft)
      return clone(book)
    },
    async save(definition){
      const result=await api('/api/dialogue',{definition,revision})
      revision=result.revision
      S.project.characters=clone(definition.characters)
      dirty=false
      msg('已保存 · 重新进入游戏后生效')
    }
  }
  const handlers={choice:()=>edge('choices'),branch:()=>edge('branches'),inherit:()=>updateLine(line,{presentation:{}}),act:()=>create('act'),new:()=>create('new'),copy:()=>create('copy'),prev:()=>{line--;preview(true)},next:nextPlayback,play:()=>{line=0;preview(true)},'add-line':addLine,'add-character':addCharacter,'godot-preview':godotPreview,entry:()=>{
    checkpoint()
    act=act||id
    book.events.push({id:act,trigger:'cabin',priority:40,once:true})
    render()
  },undo:()=>$('undoEdit').click(),redo:()=>$('redoEdit').click()}
  page.querySelectorAll('[data-do]').forEach(b=>b.onclick=handlers[b.dataset.do])
  q('[data-do="layout"]').onclick=()=>{field('Layout').open=true;field('Layout').scrollIntoView({block:'nearest'})}
  q('[data-do="characters"]').onclick=showCharacters
  q('[data-do="add-animation"]').onclick=addAnimation
  q('[data-do="default-animation"]').onclick=()=>setDefaultAnimation(field('Animation').value)
  q('[data-do="clear-animation"]').onclick=()=>setDefaultAnimation('')
  field('Search').oninput=list;field('Flags').oninput=trial
  field('Cast').onchange=()=>castFields()
  field('CastName').onchange=()=>updateCast('name',field('CastName').value.trim()||book.characters[field('Cast').value].name)
  field('CastPortrait').onchange=()=>updateCast('portrait',field('CastPortrait').value.trim())
  field('Animation').onchange=animationFields
  field('AnimationFps').onchange=()=>{checkpoint();activeAnimation().fps=Number(field('AnimationFps').value);preview()}
  field('AnimationFrames').onchange=()=>{checkpoint();activeAnimation().frames=field('AnimationFrames').value.split(/\r?\n/).map(path=>path.trim()).filter(Boolean);preview()}
  field('PortraitUpload').onchange=run(async()=>{
    const [file]=field('PortraitUpload').files
    if(!file)return
    const actor=book.characters[field('Cast').value]
    const texture=await uploadFrame(file)
    checkpoint();actor.portrait=texture
    field('PortraitUpload').value=''
    castFields();preview()
  })
  field('FrameUpload').onchange=run(async()=>{
    const animation=activeAnimation(),files=[...field('FrameUpload').files]
    if(!animation||!files.length)return
    const paths=await Promise.all(files.map(uploadFrame))
    checkpoint();animation.frames.push(...paths)
    field('FrameUpload').value=''
    animationFields();preview()
  })
  inputs.forEach(name=>field(name).oninput=()=>{
    dirty=true;msg('有未保存的修改')
    if(apply()){links();if(['Title','Next','More'].includes(name))list();if(['Style','More'].includes(name))preview()}
  })
})()
