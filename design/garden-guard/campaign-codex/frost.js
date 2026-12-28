// Static first-phase pose from the project's s7_5a_frost_ram.gd, horn() and _draw().
// No imported bitmap, battle instance, impact state or invented animation.
function frost(canvas){
  canvas.width=480; canvas.height=400;
  const c=canvas.getContext('2d'), ink='#382e40',blue='#306486',ice='#89e5ef',light='#fff6da';
  c.translate(235,325); c.scale(-3.6,3.6); c.lineJoin='round';
  function fill(color,border){
    c.fillStyle=color;c.fill();
    if(border){c.lineWidth=border;c.strokeStyle=ink;c.stroke()}
  }
  function oval(x,y,w,h,color,border){
    c.beginPath();c.ellipse(x,y,w,h,0,0,2*Math.PI);fill(color,border);
  }
  function shape(points,color,border){
    c.beginPath();for(let j=0;j<points.length;j+=2)c.lineTo(points[j],points[j+1]);
    c.closePath();fill(color,border);
  }
  function line(x,y,a,b,color,width){
    c.beginPath();c.moveTo(x,y);c.lineTo(a,b);c.lineWidth=width;c.strokeStyle=color;c.stroke();
  }
  function horn(x,y,far){
    c.save();c.translate(x,y);
    shape([-8,-6,1,-10,11,-6,18,-7,26,-13,31,-22,32,-11,29,-2,22,5,11,10,1,11,-7,6],far?'#c18862':'#ffcc80',2.6);
    shape([4,-7,15,-4,23,-8,29,-15,24,-3,15,2,7,2],light);
    for(let i=0;i<2;i++)line(3+i*7,-6+i*2,5+i*7,8-i,'#966245',1.7);
    c.restore();
  }
  oval(0,1,44,8,'#35324e66');
  for(let i=0;i<4;i++){
    const x=(i%2?18:-30)+(i<2?9:-5),w=i%2?9:7;
    oval(x,-9,w,10,i<2?'#815253':'#ad6b55',2);oval(x+1,-3,w,4,ink);
  }
  oval(-42,-32,9,7,'#e49360',2);oval(-10,-32,35,22,'#9e5748',2.6);oval(-9,-37,32,18,'#d88552');
  for(let i=0;i<3;i++){
    c.save();c.translate(-36+i*14,-47-i*5);
    shape([-8,13,-3,-3,9,-9,22,-3,16,18,5,22],blue,2.4);
    shape([-6,11,-2,-2,9,-7,19,-3,10,3,5,13],'#82acc0');
    line(-1,-1,8,-5,light,2.5);c.restore();
  }
  horn(16,-48,true);
  oval(12,-38,25,28,'#633f47',2.5);oval(20,-35,23,23,'#dc8252',2.5);
  oval(32,-26,16,12,'#ffdbad',2);oval(43,-28,5,4,ink);oval(26,-39,4,5,ink);
  oval(27,-40,1.6,1.6,light);line(20,-48,32,-43,ink,3);
  oval(-8,-36,13,15,'#aa6b4d',2);horn(-13,-32,false);
  shape([4,-55,13,-69,25,-64,32,-52,17,-46],blue,2);
  shape([11,-56,15,-65,22,-61,18,-50],ice);
}
