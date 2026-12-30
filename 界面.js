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
  // 把界面上的“登录”入口藏起来：本机模式、用自己的 API 密钥，都不用登录。只是不显示，没有改 Sokuji 本身，关掉重开（不经过一键同传）它还在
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
  },
  // ---- 下面这些是“安装.bat”第一次设置用的 ----
  // 把某个下拉框选成文字以 prefix 开头的那一项。which：第几个符合条件的下拉框（从 0 数）
  selByOption: function (prefix, which) {
    var ss = Array.from(document.querySelectorAll('select')).filter(function (s) {
      return s.getBoundingClientRect().width > 0 && Array.from(s.options).some(function (o) { return o.text.trim().indexOf(prefix) === 0; });
    });
    var s = ss[which || 0]; if (!s) return '没找到下拉框 ' + prefix;
    var o = Array.from(s.options).find(function (o) { return o.text.trim().indexOf(prefix) === 0; });
    if (s.value !== o.value) { Object.getOwnPropertyDescriptor(HTMLSelectElement.prototype, 'value').set.call(s, o.value); s.dispatchEvent(new Event('change', { bubbles: true })); }
    return 'ok';
  },
  // 有几个下拉框里带这一项、现在各选的是什么
  selState: function (prefix) {
    return Array.from(document.querySelectorAll('select')).filter(function (s) {
      return s.getBoundingClientRect().width > 0 && Array.from(s.options).some(function (o) { return o.text.trim().indexOf(prefix) === 0; });
    }).map(function (s) { return (s.options[s.selectedIndex] ? s.options[s.selectedIndex].text.trim() : '').slice(0, 12); }).join(' / ');
  },
  // 把名字叫 label 的滑块拖到 value
  setRange: function (label, value) {
    var xs = Array.from(document.querySelectorAll('input[type=range]')).filter(function (x) { return x.getBoundingClientRect().width > 0; });
    for (var i = 0; i < xs.length; i++) {
      var p = xs[i], lab = '';
      for (var k = 0; k < 5 && !lab; k++) { p = p.parentElement; var t = p.innerText.trim().split('\n')[0]; if (t && t.length < 14) lab = t; }
      if (lab === label) {
        Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, 'value').set.call(xs[i], String(value));
        xs[i].dispatchEvent(new Event('input', { bubbles: true })); xs[i].dispatchEvent(new Event('change', { bubbles: true }));
        return 'ok ' + xs[i].value;
      }
    }
    return '没找到滑块 ' + label;
  },
  // 在名字叫 label 的那一行里，点文字是 option 的那个按钮（噪声抑制、回声消除这种一排按钮）
  pressIn: function (label, option) {
    var l = Array.from(document.querySelectorAll('*')).filter(function (x) { return x.children.length === 0 && x.innerText && x.innerText.trim() === label && x.getBoundingClientRect().width > 0; })[0];
    if (!l) return '没找到 ' + label;
    var row = l;
    for (var k = 0; k < 6; k++) {
      row = row.parentElement; var bs = Array.from(row.querySelectorAll('button'));
      var b = bs.find(function (b) { return b.innerText.trim() === option; });
      if (b) { b.click(); return 'ok'; }
    }
    return '没找到按钮 ' + option;
  },
  // 模型库里某个模型现在的状态：使用中 / 已下载 / 37% / 下载（还没下）/ 没找到；没下的话带上“下载”按钮的位置
  model: function (name) {
    var rows = Array.from(document.querySelectorAll('div')).filter(function (x) {
      return x.innerText && x.innerText.trim().split('\n')[0] === name && x.getBoundingClientRect().width > 300;
    }).sort(function (a, b) { return a.querySelectorAll('*').length - b.querySelectorAll('*').length; });
    var row = rows.find(function (r) { return /使用中|已下载|下载|%/.test(r.innerText); });
    if (!row) return { state: '没找到' };
    var t = row.innerText;
    if (t.indexOf('使用中') >= 0) return { state: '使用中' };
    if (t.indexOf('已下载') >= 0) return { state: '已下载' };
    var m = t.match(/(\d+)\s*%/); if (m) return { state: m[1] + '%' };
    var b = Array.from(row.querySelectorAll('button')).find(function (b) { return b.innerText.trim() === '下载'; });
    if (!b) return { state: '不明', text: t.replace(/\n+/g, ' ').slice(0, 80) };
    b.scrollIntoView({ block: 'center' }); var r = b.getBoundingClientRect();
    return { state: '下载', x: Math.round(r.x + r.width / 2), y: Math.round(r.y + r.height / 2) };
  },
  // 页面上第一个下拉框（向导第 1 步的界面语言）选成带“简体”的那一项
  uiChinese: function () {
    var s = document.querySelector('select'); if (!s) return 'no';
    var o = Array.from(s.options).find(function (o) { return o.text.indexOf('简体') >= 0; }); if (!o) return 'no';
    Object.getOwnPropertyDescriptor(HTMLSelectElement.prototype, 'value').set.call(s, o.value); s.dispatchEvent(new Event('change', { bubbles: true })); return 'ok';
  },
  // 点一张卡片或一个选项：第一行文字是 text 的那个
  choose: function (text) {
    var xs = Array.from(document.querySelectorAll('button,label,div,span,li,[role=radio]')).filter(function (x) {
      return x.innerText && x.innerText.trim().split('\n')[0] === text && x.getBoundingClientRect().width > 0;
    }).sort(function (a, b) { return a.querySelectorAll('*').length - b.querySelectorAll('*').length; });
    if (!xs.length) return false;
    (xs[0].closest('button,label,[role=radio]') || xs[0]).click(); return true;
  }
};
true
