'use strict';
const svgNS='http://www.w3.org/2000/svg';
function svgElement(tag,attrs={}){
 const element=document.createElementNS(svgNS,tag);
 for(const [key,value] of Object.entries(attrs))element.setAttribute(key,value);
 return element;
}
const W={pendingLink:null,chat:[],story:null};
function dirty(){ $('dirty').textContent='● 未保存' }
function button(text,action,className=''){const b=document.createElement('button');b.textContent=text;b.className=className;b.onclick=run(action);return b}
// Thumbnail cards replace the former customer directory list.
const workspaceListCustomers=listCustomers,workspaceShowCustomer=showCustomer;
function customerCards(){const box=$('customerCards');box.replaceChildren();for(const c of S.project.customers){const card=button(c.name,()=>{showCustomer(c)},'customer-card'+(S.customer?.id===c.id?' selected':''));card.dataset.customer=c.id;const image=document.createElement('img');image.src='/asset?path='+encodeURIComponent(c.texture);image.alt=c.name;card.prepend(image);box.append(card)}}
listCustomers=function(){workspaceListCustomers();customerCards()};
showCustomer=function(c){workspaceShowCustomer(c);customerCards()};
// Encounter preview: every story owns an independent conversation graph.
const workspaceShowStories=showStories,workspaceShowNode=showNode,workspaceReadNode=readNode,workspaceAddChoice=addChoice;
showStories=function(index=0){workspaceShowStories(index);W.story=S.story;W.chat=[];W.pendingLink=null;$('meetingPane').hidden=!S.story;if(S.story){W.chat=[{node:S.story.start}];$('meetingTitle').textContent=S.story.name||S.story.id;$('selectedMeeting').textContent='本次见面：'+(S.story.name||S.story.id);renderChat()}else $('selectedMeeting').textContent='点击新增见面，开始编排对话'};
showNode=function(id){workspaceShowNode(id);document.querySelectorAll('.bubble').forEach(b=>b.classList.toggle('selected',b.dataset.node===id));updateLinkHint()};
readNode=function(){workspaceReadNode();if(S.story&&S.node){[...$('choices').children].forEach((row,i)=>{const choice=S.story.nodes[S.node].choices[i];choice.effects={...row._effects,...choice.effects}});updateLinkHint()}};
addChoice=function(choice){workspaceAddChoice(choice);const row=$('choices').lastElementChild,select=row.querySelector('select');row._effects=clone(choice?.effects||{});select.hidden=true;const target=button('连到 '+(select.value||'结束'),()=>{readNode();W.pendingLink={node:S.node,index:[...$('choices').children].indexOf(row)};updateLinkHint();$('graph').scrollIntoView({block:'center',behavior:'smooth'})},'choice-target');target.draggable=true;target.ondragstart=e=>e.dataTransfer.setData('application/x-metro-link',JSON.stringify({node:S.node,index:[...$('choices').children].indexOf(row)}));row.insertBefore(target,select);row.append(button('以此回答结束',()=>{readNode();const index=[...$('choices').children].indexOf(row);S.story.nodes[S.node].choices[index].next='';select.value='';target.textContent='连到 结束';drawGraph();renderChat();dirty()}));row.append(button('新一轮回应',()=>{readNode();const from=S.node,index=[...$('choices').children].indexOf(row),meeting=new MeetingDialogue(S.story),id=meeting.createTurn(S.customer.name);S.story.nodes[from].choices[index].next=id;showNode(id);W.chat=[{node:from},{reply:true,from,index},{node:id}];renderChat();dirty()}));};
function updateLinkHint(){if(!$('linkHint'))return;$('linkHint').textContent=W.pendingLink?'点击目标节点或把连接端点拖到节点上':S.node?'下一轮：'+(S.story.nodes[S.node]?.next||'结束'):''}
function syncChatEdit(entry,value){if(entry.reply){const choice=S.story.nodes[entry.from].choices[entry.index];choice.text=value;if(S.node===entry.from){const row=$('choices').children[entry.index];if(row)row.querySelector('input').value=value}}else{S.story.nodes[entry.node].text=value;if(S.node===entry.node)$('nodeText').value=value}dirty();drawGraph()}
function renderChat(){
  if(!S.story)return;const log=$('chatLog');log.replaceChildren();
  for(const entry of W.chat){const node=entry.reply?S.story.nodes[entry.from]:S.story.nodes[entry.node];if(!node)continue;const bubble=document.createElement('div');bubble.className='bubble'+(entry.reply?' player':'')+(!entry.reply&&entry.node===S.node?' selected':'');bubble.dataset.node=entry.reply?entry.from:entry.node;const speaker=document.createElement('small');speaker.textContent=entry.reply?'玩家':node.speaker||S.customer.name;const text=document.createElement('div');text.contentEditable='true';text.setAttribute('aria-label',entry.reply?'玩家回答文本':'NPC发言文本');text.textContent=entry.reply?node.choices[entry.index]?.text||'':node.text;text.oninput=()=>syncChatEdit(entry,text.innerText);bubble.append(speaker,text);bubble.onclick=()=>{if(S.node!==bubble.dataset.node){readNode();showNode(bubble.dataset.node)}};log.append(bubble)}
  const replies=$('chatReplies');replies.replaceChildren();const last=W.chat.at(-1);if(!last||last.reply)return;const node=S.story.nodes[last.node];if(!node)return;
  for(const[choice,index]of(node.choices||[]).map((c,i)=>[c,i]))replies.append(button(choice.text||'玩家回答',()=>previewAdvance(choice.next,{reply:true,from:last.node,index})));
  if(!(node.choices||[]).length)replies.append(button(node.next?'继续 NPC 发言':'结束本次见面',()=>previewAdvance(node.next)));
  log.scrollTop=log.scrollHeight;
}
function previewAdvance(next,reply=null){readNode();if(W.chat.length>200){status('当前路径过长，点击从头预览重新开始。',true);return}if(reply)W.chat.push(reply);if(next&&S.story.nodes[next]){W.chat.push({node:next});showNode(next);renderChat()}else{renderChat();$('chatReplies').replaceChildren(button('本次见面结束 · 从头预览',restartMeeting))}}
function restartMeeting(){readNode();W.chat=[{node:S.story.start}];showNode(S.story.start);renderChat()}
$('restartMeeting').onclick=restartMeeting;
$('appendSpeech').onclick=run(()=>{readNode();const from=S.node,id=new MeetingDialogue(S.story).appendSpeech(from,S.customer.name);showNode(id);W.chat=[{node:from},{node:id}];renderChat();dirty()});
$('appendReply').onclick=run(()=>{readNode();const from=S.node,id=new MeetingDialogue(S.story).appendReply(from,S.customer.name),index=S.story.nodes[from].choices.length-1;showNode(id);W.chat=[{node:from},{reply:true,from,index},{node:id}];renderChat();dirty()});
$('linkNext').onclick=()=>{readNode();W.pendingLink={node:S.node,index:-1};updateLinkHint()};$('clearNext').onclick=()=>{S.story.nodes[S.node].next='';$('nodeNext').value='';W.pendingLink=null;drawGraph();updateLinkHint();dirty()};
// Conversation graph: drag nodes to arrange; drag output dots to connect turns.
const originalGraph=$('graph');originalGraph.replaceWith(originalGraph.cloneNode(true));
nodePos=function(id,index){return S.story.nodes[id].editor_position||[30+(index%3)*320,35+Math.floor(index/3)*240]};
function nodeHeight(node){return 110+Math.max(1,(node.choices||[]).length)*25}
function graphNodeAt(x,y){for(const[id,index]of Object.keys(S.story?.nodes||{}).map((id,i)=>[id,i])){const[a,b]=nodePos(id,index);if(x>=a-8&&x<=a+235&&y>=b&&y<=b+nodeHeight(S.story.nodes[id]))return id}return null}
function outputPorts(id,index){const[x,y]=nodePos(id,index),node=S.story.nodes[id];const ports=(node.choices||[]).map((c,i)=>({node:id,index:i,x:x+225,y:y+98+i*25,label:c.text||'玩家回答',target:c.next}));ports.push({node:id,index:-1,x:x+225,y:y+nodeHeight(node)-12,label:'NPC 继续',target:node.next});return ports}
function linkTurn(link,target){if(!target)return;const node=S.story.nodes[link.node];if(link.index===-1)node.next=target;else node.choices[link.index].next=target;W.pendingLink=null;showNode(link.node);drawGraph();renderChat();dirty()}
drawGraph=function(){
  if(!S.story)return;const ids=Object.keys(S.story.nodes),canvas=$('graph'),ctx=canvas.getContext('2d');canvas.height=Math.max(340,...ids.map((id,i)=>nodePos(id,i)[1]+nodeHeight(S.story.nodes[id])+35));ctx.clearRect(0,0,1000,canvas.height);ctx.lineWidth=2;
  ids.forEach((id,i)=>{for(const port of outputPorts(id,i)){if(!S.story.nodes[port.target])continue;const targetIndex=ids.indexOf(port.target),[x,y]=nodePos(port.target,targetIndex),bend=port.x+25;ctx.strokeStyle=port.index<0?'#a6dccc':'#dcb4d7';ctx.beginPath();ctx.moveTo(port.x,port.y);ctx.lineTo(bend,port.y);ctx.lineTo(bend,y-15);ctx.lineTo(x-15,y-15);ctx.lineTo(x-15,y+25);ctx.lineTo(x,y+25);ctx.stroke();ctx.fillStyle=ctx.strokeStyle;ctx.beginPath();ctx.moveTo(x,y+25);ctx.lineTo(x-9,y+20);ctx.lineTo(x-9,y+30);ctx.fill()}});
  ids.forEach((id,i)=>{const[x,y]=nodePos(id,i),node=S.story.nodes[id],height=nodeHeight(node);ctx.fillStyle=id===S.node?'#5d4967':'#323746';ctx.fillRect(x,y,225,height);ctx.strokeStyle=id===S.story.start?'#efc488':'#87798e';ctx.strokeRect(x,y,225,height);ctx.fillStyle='#f3dfc2';ctx.font='15px sans-serif';ctx.fillText((id===S.story.start?'▶ ':'')+(node.speaker||S.customer.name).slice(0,14),x+10,y+22);ctx.font='12px sans-serif';ctx.fillStyle='#c2b6ce';ctx.fillText(id,x+10,y+42);ctx.fillStyle='#f1e8df';ctx.fillText((node.text||'').replaceAll('\n',' ').slice(0,18),x+10,y+66);for(const port of outputPorts(id,i)){ctx.fillStyle=port.index<0?'#a6dccc':'#dfb5da';ctx.beginPath();ctx.arc(port.x,port.y,7,0,Math.PI*2);ctx.fill();ctx.fillText(port.label.slice(0,15),x+10,port.y+4)}});
};
$('graph').onpointerdown=e=>{try{readNode();const[x,y]=graphPoint(e),ids=Object.keys(S.story?.nodes||{});for(const[id,i]of ids.map((id,i)=>[id,i]))for(const port of outputPorts(id,i))if(Math.hypot(x-port.x,y-port.y)<=12){S.drag={kind:'graphLink',link:{node:id,index:port.index}};$('graph').setPointerCapture(e.pointerId);return}const id=graphNodeAt(x,y);if(!id)return;if(W.pendingLink){linkTurn(W.pendingLink,id);return}showNode(id);const[a,b]=nodePos(id,ids.indexOf(id));S.drag={kind:'node',id,offset:[x-a,y-b]};$('graph').setPointerCapture(e.pointerId)}catch(error){status(error.message,true)}};
$('graph').onpointermove=e=>{if(S.drag?.kind==='graphLink'){drawGraph();const[x,y]=graphPoint(e),ids=Object.keys(S.story.nodes),link=S.drag.link,port=outputPorts(link.node,ids.indexOf(link.node)).find(p=>p.index===link.index),ctx=$('graph').getContext('2d');ctx.strokeStyle='#efc488';ctx.setLineDash([6,4]);ctx.beginPath();ctx.moveTo(port.x,port.y);ctx.lineTo(x,y);ctx.stroke();ctx.setLineDash([])}if(S.drag?.kind==='node'){const[x,y]=graphPoint(e);S.story.nodes[S.drag.id].editor_position=[Math.max(0,Math.min(755,x-S.drag.offset[0])),Math.max(0,y-S.drag.offset[1])];drawGraph();dirty()}};
$('graph').onpointerup=e=>{if(S.drag?.kind==='graphLink'){const[x,y]=graphPoint(e);linkTurn(S.drag.link,graphNodeAt(x,y))}S.drag=null};$('graph').onpointercancel=()=>S.drag=null;
$('graph').ondragover=e=>e.preventDefault();$('graph').ondrop=e=>{e.preventDefault();try{readNode();const[x,y]=graphPoint(e);linkTurn(JSON.parse(e.dataTransfer.getData('application/x-metro-link')),graphNodeAt(x,y))}catch(error){status(error.message,true)}};
$('autoLayout').onclick=()=>{Object.values(S.story.nodes).forEach(n=>delete n.editor_position);drawGraph();dirty()};
// Create unique encounter IDs and select encounters from the retained event-line canvas.
$('newStory').onclick=run(()=>{readStory();let index=1;while(S.customer.stories.some(s=>s.id===`meeting_${index}`))index++;S.customer.stories.push({id:`meeting_${index}`,name:'新的见面',kind:'meeting',priority:10,once:true,contexts:['trade'],conditions:{},start:'start',nodes:{start:{speaker:S.customer.name,text:'你好。',choices:[]}}});showStories(S.customer.stories.length-1);dirty()});
$('newStory').textContent='＋ 新增见面对话';
for(const id of['nodeText','speaker'])$(id).addEventListener('change',()=>{readNode();renderChat();drawGraph();dirty()});
document.addEventListener('keydown',e=>{if(e.key==='Escape'){W.pendingLink=null;updateLinkHint()}});
if(S.project){listCustomers();showCustomer(S.customer)}

const deleteTurn=$('deleteNode').onclick;$('deleteNode').onclick=()=>{deleteTurn();W.pendingLink=null;W.chat=[{node:S.story.start}];renderChat();dirty()};

const editorHeader=document.querySelector('header');
function sizeHeader(){document.documentElement.style.setProperty('--editor-header-height',editorHeader.offsetHeight+'px')}
new ResizeObserver(sizeHeader).observe(editorHeader);sizeHeader();

const renameTurn=$('renameNode').onclick;$('renameNode').onclick=async()=>{await renameTurn();W.pendingLink=null;W.chat=[{node:S.story.start}];renderChat();dirty()};
