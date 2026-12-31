// Rotations converted from the supplied MATLAB getPieceShapes matrices.
const pieces=[[[[0, 0], [1, 0], [2, 0], [3, 0]], [[0, 0], [0, 1], [0, 2], [0, 3]]], [[[0, 0], [1, 0], [0, 1], [1, 1]]], [[[0, 0], [1, 0], [2, 0], [1, 1]], [[1, 0], [0, 1], [1, 1], [1, 2]], [[1, 0], [0, 1], [1, 1], [2, 1]], [[0, 0], [0, 1], [1, 1], [0, 2]]], [[[1, 0], [2, 0], [0, 1], [1, 1]], [[0, 0], [0, 1], [1, 1], [1, 2]]], [[[0, 0], [1, 0], [1, 1], [2, 1]], [[1, 0], [0, 1], [1, 1], [0, 2]]], [[[0, 0], [0, 1], [1, 1], [2, 1]], [[0, 0], [1, 0], [0, 1], [0, 2]], [[0, 0], [1, 0], [2, 0], [2, 1]], [[1, 0], [1, 1], [0, 2], [1, 2]]], [[[2, 0], [0, 1], [1, 1], [2, 1]], [[0, 0], [0, 1], [0, 2], [1, 2]], [[0, 0], [1, 0], [2, 0], [0, 1]], [[0, 0], [1, 0], [1, 1], [1, 2]]]];
class Blockfall {
 constructor(seed=Date.now(),challenge=false){
  this.seed=seed>>>0;this.challenge=challenge;this.grid=Array.from({length:20},()=>Array(10).fill(0));
  this.queue=[];this.hold=0;this.used=false;this.paused=true;this.end='';
  this.score=this.lines=this.steps=this.pc=0;this.spawn(this.take());
 }
 take(){
  if(this.queue.length<6){
   let a=[1,2,3,4,5,6,7];
   for(let i=6;i;i--){
    this.seed=(Math.imul(this.seed,1664525)+1013904223)>>>0;
    let j=Math.floor(this.seed/4294967296*(i+1));[a[i],a[j]]=[a[j],a[i]];
   }
   this.queue.push(...a);
  }
  return this.queue.shift();
 }
 spawn(id){
  this.id=id;this.r=this.y=this.gravity=this.lock=this.resets=0;
  this.x=Math.floor((10-this.width())/2);
  if(!this.fits(this.x,0))this.end='堆叠到顶';
 }
 shape(r=this.r){return pieces[this.id-1][r]}
 width(){return 1+Math.max(...this.shape().map(p=>p[0]))}
 fits(x,y,r=this.r){return this.shape(r).every(([a,b])=>this.grid[y+b]?.[x+a]===0)}
 landing(){let y=this.y;while(this.fits(this.x,y+1))y++;return y}
 get level(){return 1+Math.floor(this.lines/10)}
 move(dx,dy,dr=0){
  let n=pieces[this.id-1].length,r=(this.r+dr+n)%n;
  if(dr&&n===1)return false;
  for(let [a,b] of dr?[[0,0],[-1,0],[1,0],[-2,0],[2,0],[0,-1],[0,-2],[0,-3]]:[[0,0]]){
   let x=this.x+dx+a,y=this.y+dy+b;
   if(!this.fits(x,y,r))continue;
   if(dy || (this.lock>0&&this.resets++<15))this.lock=0;
   this.x=x;this.y=y;this.r=r;return true;
  }
  return false;
 }
 place(){
  for(let [a,b] of this.shape())this.grid[this.y+b][this.x+a]=this.id;
  this.grid=this.grid.filter(row=>row.includes(0));
  let n=20-this.grid.length;
  while(this.grid.length<20)this.grid.unshift(Array(10).fill(0));
  this.score+=[0,100,300,500,800][n]*this.level;this.lines+=n;this.steps++;
  if(n&&this.grid.every(row=>!row.some(Boolean))){
   this.pc++;this.score+=1500;
   if(this.challenge)this.end='全清成功！';
  }
  if(this.challenge&&this.steps>=100&&!this.end)this.end='百步用尽';
  this.used=false;if(!this.end)this.spawn(this.take());
 }
 input(k){
  if(this.paused||this.end)return;
  switch(k){
   case 'ArrowLeft':case 'ArrowRight':this.move(k==='ArrowLeft'?-1:1,0);break;
   case 'ArrowUp':case 'KeyX':case 'KeyZ':this.move(0,0,k==='KeyZ'?1:-1);break;
   case 'ArrowDown':if(this.move(0,1))this.score++;break;
   case 'Space':{let y=this.landing();this.score+=2*(y-this.y);this.y=y;this.place();break}
   case 'KeyC':if(!this.used){let old=this.id;this.spawn(this.hold||this.take());this.hold=old;this.used=true}break;
  }
 }
 tick(){
  if(this.paused||this.end)return;
  if(++this.gravity>=Math.max(4,Math.round(52*.84**(this.level-1)))){this.gravity=0;this.move(0,1)}
  if(!this.fits(this.x,this.y+1)&&++this.lock>=30)this.place();
 }
 save(){return JSON.stringify(this)}
 static restore(s){return Object.assign(Object.create(Blockfall.prototype),JSON.parse(s))}
}
export { Blockfall };
