// 生成 Core 统一窗口外框与左侧导航（参照 Core v0.16.1 / v1.26.1 实机截图）
function yiboFrame(opts){
  const forever = opts.target !== 'mists';
  const ver = forever ? 'YiboCore v0.16.1' : 'YiboCore v1.26.1';
  const q = c => `<span style="width:14px;height:14px;display:inline-block;background:${c};border:1px solid #000;flex:none"></span>`;
  const groups = forever ? [
    ['账号与角色',[['概览','#2d8f80'],['角色档案','#7a4a2a'],['角色构筑','#3a6fb0'],['阵容规划','#6ed9bd',true]]],
    ['目标与进度',[['首领追踪','#2d8f80'],['NPC交互','#3a6fb0'],['声望总览','#2d8f80']]],
    ['资源与物品',[['专业制造','#2d8f80'],['货币总览','#2d8f80'],['传承助手','#2d8f80'],['邮件助手','#2d8f80'],['物品总览','#2d8f80']]],
    ['帮助与信息',[['帮助','#b03030'],['关于','#8a5a3a']]]
  ] : [
    ['账号与角色',[['概览','#2d8f80'],['角色档案','#7a4a2a'],['隐兽寻踪','#2d8f80'],['角色构筑','#3a6fb0'],['阵容规划','#6ed9bd',true]]],
    ['目标与进度',[['首领追踪','#2d8f80'],['传说之路','#2d8f80'],['NPC交互','#3a6fb0'],['声望总览','#2d8f80'],['行动中心','#2d8f80'],['账号待办','#2d8f80']]],
    ['资源与物品',[['专业制造','#2d8f80'],['货币总览','#2d8f80'],['邮件助手','#2d8f80'],['物品总览','#2d8f80']]],
    ['帮助与信息',[['帮助','#b03030'],['关于','#8a5a3a']]]
  ];
  let nav = '';
  for (const [g, items] of groups){
    nav += `<div class="g">${g}</div>`;
    for (const [n,c,on] of items) nav += `<div class="i${on?' on':''}">${q(c)}${n}</div>`;
  }
  nav += `<div class="fold">«  收起侧栏</div>`;
  const main = document.getElementById('main');
  const html = `<div class="win">
    <div class="title"><span class="logo"></span><span class="t">${ver}  ·  阵容规划</span><span class="sp"></span>
      <span class="btn">角色排序：跟随系统（自定义） <span class="mut">v</span></span><span class="btn">设置</span><span class="x">×</span></div>
    <div class="body"><div class="nav">${nav}</div><div class="main" id="mainInner"></div></div></div>`;
  const tpl = main.innerHTML; main.outerHTML = html;
  document.getElementById('mainInner').innerHTML = tpl;
}
