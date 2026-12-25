(function () {
  try {
    var q = (location.search.match(/[?&]saison=([a-z]+)/) || [])[1];
    var d = new Date(), m = d.getMonth() + 1, t = d.getDate(), s;
    if (q) s = q;
    else if ((m === 12 && t >= 31) || (m === 1 && t === 1)) s = 'silvester';
    else if (m === 12 || (m === 1 && t <= 6)) s = 'weihnachten';
    else if (m <= 2) s = 'winter';
    else if (m <= 5) s = 'fruehling';
    else if (m <= 8) s = 'sommer';
    else s = 'herbst';
    if (s === 'aus') return;
    var reduce = window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches;
    var W = window.innerWidth, narrow = W < 640;
    var css = '#saison{position:fixed;left:0;top:0;right:0;bottom:0;pointer-events:none;overflow:hidden;z-index:5}' +
      '#saison *{pointer-events:none;user-select:none}' +
      '.sf{position:absolute;top:0;will-change:transform;line-height:1;animation:sfall linear infinite}' +
      '.sr{animation-name:srise}' +
      '@keyframes sfall{0%{transform:translate3d(0,-8vh,0) rotate(0deg)}50%{transform:translate3d(var(--dx),52vh,0) rotate(var(--r))}100%{transform:translate3d(0,110vh,0) rotate(calc(var(--r)*2))}}' +
      '@keyframes srise{0%{transform:translate3d(0,108vh,0)}50%{transform:translate3d(var(--dx),55vh,0)}100%{transform:translate3d(0,-10vh,0)}}' +
      '.sc{position:absolute;line-height:1;animation:sbob 4s ease-in-out infinite;filter:drop-shadow(0 2px 4px rgba(0,0,0,.45))}' +
      '@keyframes sbob{0%,100%{transform:translateY(0) rotate(-3deg)}50%{transform:translateY(-6px) rotate(3deg)}}' +
      '@keyframes sspin{to{transform:rotate(360deg)}}' +
      '.gl{position:absolute;top:0;left:0;right:0;height:26px}' +
      '.gl i{position:absolute;top:0;width:8px;height:11px;border-radius:50% 50% 55% 55%;animation:stw 1.6s ease-in-out infinite}' +
      '@keyframes stw{0%,100%{opacity:1}50%{opacity:.35}}';
    var st = document.createElement('style'); st.textContent = css; document.head.appendChild(st);
    var box = document.createElement('div'); box.id = 'saison'; document.body.appendChild(box);
    function rnd(a, b) { return a + Math.random() * (b - a); }
    function edgeX() { var band = narrow ? 15 : 10; return Math.random() < 0.5 ? rnd(0, band) : rnd(100 - band, 100); }
    function parts(chars, n, smin, smax, dmin, dmax, cls, color) {
      if (reduce) return;
      for (var i = 0; i < n; i++) {
        var e = document.createElement('span');
        e.className = 'sf' + (cls ? ' ' + cls : '');
        e.textContent = chars[i % chars.length];
        var sz = rnd(smin, smax);
        e.style.cssText = 'left:' + edgeX() + 'vw;font-size:' + sz + 'px;opacity:' + rnd(0.55, 0.95).toFixed(2) +
          ';animation-duration:' + rnd(dmin, dmax).toFixed(1) + 's;animation-delay:-' + rnd(0, dmax).toFixed(1) +
          's;--dx:' + rnd(-40, 40).toFixed(0) + 'px;--r:' + rnd(-180, 180).toFixed(0) + 'deg' +
          (color ? ';color:' + color + ';text-shadow:0 0 6px rgba(190,225,255,.8)' : '');
        box.appendChild(e);
      }
    }
    function corner(ch, size, pos, extra) {
      if (narrow) return;
      var e = document.createElement('span');
      e.className = 'sc'; e.textContent = ch;
      e.style.cssText = 'font-size:' + size + 'px;' + pos + (extra || '');
      box.appendChild(e);
    }
    function garland() {
      var g = document.createElement('div'); g.className = 'gl';
      var cols = ['#ff4d4d', '#ffd23b', '#3bd16f', '#4da3ff'];
      var n = Math.ceil(W / 28);
      var wire = document.createElement('div');
      wire.style.cssText = 'position:absolute;left:0;right:0;top:0;height:2px;background:rgba(20,20,20,.55)';
      g.appendChild(wire);
      for (var i = 0; i < n; i++) {
        var b = document.createElement('i');
        var c = cols[i % 4];
        b.style.cssText = 'left:' + (i * 28 + 6) + 'px;margin-top:' + (i % 2 ? 2 : 0) + 'px;background:' + c + ';box-shadow:0 0 10px ' + c +
          (reduce ? '' : ';animation-delay:-' + (i % 4 * 0.4).toFixed(1) + 's') + (reduce ? ';animation:none' : '');
        g.appendChild(b);
      }
      box.appendChild(g);
    }
    var n = narrow ? 1 : 1.4;
    if (s === 'weihnachten') {
      parts(['❄\uFE0E'], Math.round(13 * n), 10, 22, 9, 17, '', '#e8f6ff');
      garland();
      corner('🎅', 44, 'right:10px;bottom:64px');
      corner('🎄', 44, 'left:10px;bottom:110px');
    } else if (s === 'winter') {
      parts(['❄\uFE0E'], Math.round(14 * n), 8, 20, 9, 18, '', '#e8f6ff');
      corner('⛄', 40, 'right:10px;bottom:64px');
    } else if (s === 'fruehling') {
      parts(['🌸', '🌼', '🌸'], Math.round(11 * n), 14, 24, 11, 20);
      corner('🌷', 38, 'left:10px;bottom:110px');
      corner('🐝', 28, 'right:14px;bottom:70px');
    } else if (s === 'sommer') {
      parts(['🦋', '✨', '🦋'], Math.round(6 * n), 18, 26, 18, 30, 'sr');
      corner('☀️', 54, 'right:12px;top:10px;animation:sspin 60s linear infinite');
      corner('🌻', 40, 'left:10px;bottom:110px');
    } else if (s === 'herbst') {
      parts(['🍂', '🍁', '🍂', '🍃'], Math.round(12 * n), 16, 30, 10, 19);
      corner('🍄', 36, 'left:10px;bottom:110px');
      corner('🌰', 28, 'right:14px;bottom:70px');
    } else if (s === 'silvester') {
      parts(['🎉', '✨', '🎊', '✨'], Math.round(13 * n), 14, 24, 7, 13);
      corner('🎆', 48, 'left:10px;bottom:110px');
      corner('🥂', 40, 'right:10px;bottom:64px');
    }
  } catch (e) {}
})();
