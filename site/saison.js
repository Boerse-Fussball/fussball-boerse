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
    var n = narrow ? 1 : 1.3;
    function sun() {
      var a = document.createElement('div');
      a.style.cssText = 'position:absolute;right:-110px;top:-110px;width:340px;height:340px;border-radius:50%;background:radial-gradient(circle,rgba(255,214,90,.55) 0%,rgba(255,200,70,.22) 42%,rgba(255,200,70,0) 72%)' + (reduce ? '' : ';animation:ssun 9s ease-in-out infinite');
      box.appendChild(a);
      var r = document.createElement('div');
      r.style.cssText = 'position:absolute;right:0;top:0;width:460px;height:460px;background:repeating-conic-gradient(from 180deg at 100% 0,rgba(255,235,150,.12) 0 5deg,rgba(255,235,150,0) 5deg 15deg);-webkit-mask-image:radial-gradient(circle at 100% 0,#000 0,rgba(0,0,0,0) 70%);mask-image:radial-gradient(circle at 100% 0,#000 0,rgba(0,0,0,0) 70%)';
      box.appendChild(r);
    }
    function snow() {
      if (reduce) return;
      for (var i = 0; i < 46; i++) {
        var e = document.createElement('span');
        e.className = 'sf sz';
        var d = rnd(1.4, 3.2).toFixed(1);
        var x = i % 2 ? rnd(0, 4.5) : rnd(95.5, 100);
        e.style.cssText = 'left:' + x.toFixed(1) + 'vw;width:' + d + 'px;height:' + d + 'px;border-radius:50%;background:#fff;opacity:' + rnd(0.5, 0.9).toFixed(2) +
          ';animation-duration:' + rnd(14, 26).toFixed(1) + 's;animation-delay:-' + rnd(0, 26).toFixed(1) + 's;--dx:' + rnd(-14, 14).toFixed(0) + 'px;--r:0deg';
        box.appendChild(e);
      }
    }
    var kf = document.createElement('style');
    kf.textContent = '.sz{animation-name:szfall}@keyframes szfall{0%{transform:translate3d(0,-3vh,0);opacity:0}15%{opacity:.85}85%{opacity:.85}100%{transform:translate3d(var(--dx),50vh,0);opacity:0}}@keyframes ssun{0%,100%{opacity:.8;transform:scale(1)}50%{opacity:1;transform:scale(1.06)}}.sc.still{animation:none}';
    document.head.appendChild(kf);
    if (s === 'weihnachten') {
      snow();
      var sa = document.createElement('span'); sa.className = 'sc still';
      sa.style.cssText = 'font-size:26px;right:-9px;top:40vh;transform:rotate(-20deg)'; sa.textContent = '🎅'; box.appendChild(sa);
      var wv = document.createElement('span'); wv.className = 'sc still';
      wv.style.cssText = 'font-size:13px;right:16px;top:calc(40vh - 8px)'; wv.textContent = '👋'; box.appendChild(wv);
    } else if (s === 'winter') {
      snow();
    } else if (s === 'fruehling') {
      parts(['🌸', '🌼', '🌸'], Math.round(5 * n), 10, 15, 12, 20);
    } else if (s === 'sommer') {
      sun();
    } else if (s === 'herbst') {
      parts(['🍂', '🍁', '🍂', '🍃'], Math.round(8 * n), 9, 14, 11, 19);
    } else if (s === 'silvester') {
      parts(['🎉', '✨', '🎊', '✨'], Math.round(7 * n), 12, 18, 8, 14);
    }
  } catch (e) {}
})();
