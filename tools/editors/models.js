'use strict';
/** One encounter contains a graph of NPC turns and player replies, not one sentence. */
class MeetingDialogue {
  constructor(story){this.story=story}
  node(id){return this.story.nodes[id]}
  createTurn(speaker,text='新的发言'){let index=1;while(this.story.nodes[`node_${index}`])index++;const id=`node_${index}`;this.story.nodes[id]={speaker,text,choices:[]};return id}
  appendSpeech(from,speaker){const previous=this.node(from);const id=this.createTurn(speaker);this.node(id).next=previous.next||'';this.node(id).choices=previous.choices||[];previous.choices=[];previous.next=id;return id}
  appendReply(from,speaker,text='新的回答'){const target=this.createTurn(speaker,'NPC 对这次回答的回应');this.node(from).choices??=[];this.node(from).choices.push({text,next:target,conditions:{},effects:{affection:0,trust:0}});return target}
  messages(id){const node=this.node(id);return (node.text||'').split('\n').filter(Boolean).map(text=>({speaker:node.speaker||'',text}))}
}
