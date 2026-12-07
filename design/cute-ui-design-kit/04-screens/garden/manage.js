// Wraps a page's content in the management-center chrome (s6_manage_center.gd).
// <div class="mc paper" data-page="0..7" [data-flush] [data-noscroll]> ...content... </div>
(function () {
  const NAV = [
    ['house', '小院总览'], ['sprout', '种植与托管'], ['bowl', '仓库与料理'], ['paw', '伙伴与访客'],
    ['heart', '心愿与收藏'], ['shop', '萝卜小铺'], ['trophy', '图鉴与成就'], ['settings', '系统设置'],
  ];
  const mc = document.querySelector('.mc');
  const page = Number(mc.dataset.page);
  const inner = mc.innerHTML;
  const nav = NAV.map(([ic, label], i) =>
    `<div class="it${i === page ? ' on' : ''}"><i data-i="${ic}"${i === page ? ' data-mono' : ''}></i>${label}${i === 3 && page !== 3 ? '<span class="badge dot"></span>' : ''}</div>`).join('');
  const scroll = mc.hasAttribute('data-noscroll') ? '' : `<div class="scroll"><i style="top:0;height:${mc.dataset.thumb || 46}%"></i></div>`;
  mc.innerHTML = `
    <div class="mc-head">
      <span class="mc-crest"><i data-i="sprout"></i></span>
      <span class="mc-title">${NAV[page][1]}</span>
      <span class="right"></span>
      <span class="res"><span class="ico"><i data-i="coin"></i></span><span class="num">12,345</span></span>
      <span class="btn btn-secondary btn-icon"><i data-i="minus" data-mono></i></span>
      <span class="btn-close"><i data-i="close" data-mono data-size="16" data-sw="2.6" style="color:#fff7e6"></i></span>
    </div>
    <div class="mc-rule"></div>
    <div class="mc-body">
      <div class="mc-nav">${nav}<div class="navfoot"><span class="bun" data-bun="#c2704a" data-size="30"></span>萝卜小院 · 管理中心</div></div>
      <div class="mc-content${mc.hasAttribute('data-flush') ? ' flush' : ''}"><div class="inner">${inner}</div>${scroll}</div>
    </div>
    <div class="mc-rule"></div>
    <div class="mc-foot">
      <span class="btn btn-secondary mode"><i data-i="shield"></i>塔防主线</span>
      <span class="btn btn-secondary mode"><i data-i="gamepad"></i>游乐园</span>
      <span class="btn btn-secondary mode"><i data-i="paw"></i>桌宠模式</span>
      <span class="btn btn-secondary mode"><i data-i="keyboard"></i>打字模式</span>
      <span class="btn btn-primary back"><i data-i="house" data-mono></i>返回小院</span>
    </div>`;
})();
