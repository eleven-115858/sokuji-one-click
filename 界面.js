// 一键同传用它来点 Sokuji 的界面。只在本机用：由 一键同传.ps1 通过 Sokuji 的调试口（127.0.0.1:9455）送进去。
window.__yj = {
  // 页面上有没有这几个字
  has: function (t) { return !!document.body && document.body.innerText.includes(t); },
  // 点一个文字完全相同的按钮；last 为真时点最靠下的那个
  tap: function (text, last) {
    var xs = Array.from(document.querySelectorAll('button,a,[role=tab],li,div,span')).filter(function (x) {
      return x.innerText && x.innerText.trim() === text && x.getBoundingClientRect().width > 0;
    }).sort(function (a, b) { return a.querySelectorAll('*').length - b.querySelectorAll('*').length; });
    if (!xs.length) return false;
    var n = xs[0].querySelectorAll('*').length;
    var leaf = xs.filter(function (x) { return x.querySelectorAll('*').length === n; });
    var e = last ? leaf.sort(function (a, b) { return b.getBoundingClientRect().y - a.getBoundingClientRect().y; })[0] : leaf[0];
    (e.closest('button') || e).click();
    return true;
  },
  // 在“我的麦克风”下拉框里选中名字里带 want 的那一个
  pick: function (want) {
    var s = Array.from(document.querySelectorAll('select')).find(function (s) {
      var o = Array.from(s.options);
      return o.some(function (o) { return o.text.trim() === '关闭'; }) && o.some(function (o) { return /麦克风|Microphone|Output|Mic/i.test(o.text); });
    });
    if (!s) return '没找到麦克风下拉框';
    var cut = want.replace(/\s*\(.*$/, '');
    var opts = Array.from(s.options);
    var o = opts.find(function (o) { return o.text.includes(want); }) || opts.find(function (o) { return cut && o.text.includes(cut); });
    if (!o) return '下拉框里没有 ' + want;
    if (s.value !== o.value) {
      Object.getOwnPropertyDescriptor(HTMLSelectElement.prototype, 'value').set.call(s, o.value);
      s.dispatchEvent(new Event('change', { bubbles: true }));
    }
    return 'ok ' + o.text;
    },
  // 把界面上的“登录”入口藏起来：本机模式不用登录。只是不显示，没有改 Sokuji 本身，关掉重开（不经过一键同传）它还在
  hideLogin: function () {
    var run = function () {
      Array.from(document.querySelectorAll('button,a')).forEach(function (b) {
        if (b.innerText && b.innerText.trim() === '登录') b.style.display = 'none';
      });
      Array.from(document.querySelectorAll('div')).forEach(function (d) {
        if (d.children.length < 8 && d.innerText && d.innerText.indexOf('打开实时纪要') >= 0 && d.innerText.length < 90) d.style.display = 'none';
      });
    };
    run();
    if (!window.__yjObs) { window.__yjObs = new MutationObserver(run); window.__yjObs.observe(document.body, { childList: true, subtree: true }); }
    return true;
  }
};
true
