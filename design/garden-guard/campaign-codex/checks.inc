<script>window.onerror=(msg,file,line)=>{document.title='ERROR '+msg+' '+line};window.onunhandledrejection=e=>document.title='FAIL '+e.reason;window.onload=async()=>{const d=document,w=window;  let count=0;
  const failures=[];
  const check=()=>{
    count++;
    if(d.documentElement.scrollWidth>w.innerWidth || /undefined|NaN/.test(d.querySelector('article').innerText)) failures.push(count);
  };
  document.title='LOADED'; await d.fonts.ready;
  for(const [n,expected] of [8,14,14,13].entries()){
    d.querySelectorAll('nav button')[n].click();
    if(d.querySelectorAll('#list button').length!==expected)failures.push('list'+n);
    for(let i=0;i<expected;i++){
      d.querySelectorAll('#list button')[i].click();
      if(n===0){
        for(let j=0;j<2;j++){
          d.querySelectorAll('article>.flex button')[j].click();
          for(let k=0;k<3;k++){
            d.querySelectorAll('.hero .flex button')[k].click();
            check();
            for(const b of d.querySelectorAll('.tools button'))b.click();
          }
        }
      }else check();
    }
  }
  w.openTab(2);
  w.choose(10);
  if(!d.querySelector('.scene canvas') || d.querySelector('.scene canvas').width!==480)failures.push('frost');
  w.openTab(0);
  const search=d.querySelector('input');
  search.value='余烬';
  search.dispatchEvent(new Event('input'));
  if(d.querySelectorAll('#list button').length!==1)failures.push('search');
  search.value='';
  search.dispatchEvent(new Event('input'));
  w.choose(7);
  d.querySelectorAll('.hero .flex button')[2].click();
  d.querySelector('#list').scrollTop=1000;
  const imgs=Array.from(cache.values());
  document.title='IMAGES '+imgs.length;
  await Promise.all(imgs.map(img=>new Promise(resolve=>{
    if(img.complete)resolve();
    else img.onload=img.onerror=resolve;
  })));
  for(const img of imgs)if(!img.naturalWidth)failures.push(img.src);
  if(!d.querySelector('article').innerText.includes('火垄') || /纸盾|纸叶|护盾/.test(d.querySelector('article').innerText))failures.push('cat');
  document.title='RESULT '+JSON.stringify([count,imgs.length,failures]);
}</script></html>



