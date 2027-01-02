const fs=require('node:fs'),assert=require('node:assert/strict');
const html=fs.readFileSync(__dirname+'/Blockfall.html','utf8');
const core=html.split('<script id="core">')[1].split('</script>')[0];
const Game=Function(core+';return Blockfall')();
new Function(html.split('<script>')[1].split('</script>')[0]);
function game(){let g=new Game(123,true);g.paused=false;return g}
let g=game(),bag=[g.id,...Array.from({length:69},()=>g.take())];
for(let i=0;i<70;i+=7)assert.equal(new Set(bag.slice(i,i+7)).size,7);
for(let id=1;id<=7;id++){
 g.spawn(id);for(let i=0;i<4;i++){g.input('KeyZ');assert(g.fits(g.x,g.y));assert.equal(g.shape().length,4)}
 assert.equal(g.r,0)
}
g=game();g.spawn(1);g.input('KeyZ');assert.equal(g.width(),1);
g.input('Space');assert.equal(g.steps,1);assert.equal(g.grid.flat().filter(Boolean).length,4);
function speed(lines){let a=game();a.lines=lines;let n=0;while(!a.y&&n<100){a.tick();n++}return n}
assert.equal(speed(0),52);assert(speed(10)<speed(0));assert(speed(50)<speed(10));
g=game();for(let i=0;i<1100;i++)g.tick();assert(g.steps>0);
g=game();g.input('KeyC');let saved=g.save();g.input('KeyC');assert.equal(saved,g.save());
g.paused=true;saved=g.save();g.tick();g.input('Space');assert.equal(saved,g.save());assert.equal(Game.restore(saved).save(),saved);
g=game();g.spawn(1);g.input('KeyZ');for(let row of g.grid.slice(-4)){row.fill(2);row[g.x]=0}
g.input('Space');assert.equal(g.lines,4);assert.equal(g.pc,1);assert.equal(g.end,'全清成功！');
g=game();g.steps=99;g.input('Space');assert.equal(g.end,'百步用尽');
g=game();for(let i=0;i<50&&!g.end;i++)g.input('Space');assert.equal(g.end,'堆叠到顶');
console.log('PASS: bag, shapes, Z, space, gravity, speed, lock, hold, pause, replay, clear, timeout, top-out')
