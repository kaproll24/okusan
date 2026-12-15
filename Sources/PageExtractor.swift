import Foundation

/// Web sayfasından ana metni (makale gövdesini) ayıklar.
enum PageExtractor {

    /// Sayfanın içinde çalıştırılan JavaScript. Seçili metin varsa onu, yoksa makale gövdesini döndürür.
    static let script = #"""
(function () {
  function result(title, text, sel) {
    return JSON.stringify({ title: title || '', text: text || '', selection: !!sel });
  }
  try {
    var selText = '';
    try { selText = String(window.getSelection() || '').trim(); } catch (e) {}
    if (selText.length > 30) { return result(document.title, selText, true); }

    var BAD = /(^|[\s_-])(comments?|share|sharing|social|related|recommended?|promo|advert(isement)?|ads?|sidebar|footer|menu|navbar|nav|cookie|subscribe|newsletter|breadcrumbs?|popup|modal|toolbar|taboola|outbrain|paywall|login|signup)($|[\s_-])/i;
    var BADTAGS = { NAV: 1, FOOTER: 1, ASIDE: 1, FORM: 1, SCRIPT: 1, STYLE: 1, NOSCRIPT: 1, BUTTON: 1, SELECT: 1, IFRAME: 1, SVG: 1 };

    function attrs(n) {
      var c = (typeof n.className === 'string') ? n.className : '';
      return c + ' ' + (n.id || '');
    }
    function bad(el, root, maxDepth) {
      var n = el, d = 0;
      while (n && n !== root && n !== document.body && d < maxDepth) {
        if (BADTAGS[n.tagName]) return true;
        if (BAD.test(attrs(n))) return true;
        var role = n.getAttribute ? n.getAttribute('role') : null;
        if (role === 'navigation' || role === 'complementary' || role === 'contentinfo' || role === 'banner') return true;
        n = n.parentElement; d++;
      }
      return false;
    }
    function shown(el) { return el.getClientRects().length > 0; }
    function txt(el) { return (el.innerText || '').replace(/\s+/g, ' ').trim(); }
    function linkDensity(el) {
      var all = txt(el).length;
      if (!all) return 1;
      var links = el.querySelectorAll('a'), l = 0;
      for (var i = 0; i < links.length; i++) { l += txt(links[i]).length; }
      return Math.min(l / all, 1);
    }

    // 1) Paragrafları puanlayıp en olası makale kapsayıcısını bul
    var map = new Map(), cands = [];
    function bump(el, s) {
      if (!el || el === document.documentElement) return;
      if (!map.has(el)) { map.set(el, 0); cands.push(el); }
      map.set(el, map.get(el) + s);
    }
    var ps = document.querySelectorAll('p');
    for (var i = 0; i < ps.length; i++) {
      var p = ps[i];
      var t = txt(p);
      if (t.length < 40 || !shown(p) || bad(p, null, 2)) continue;
      var s = 1 + (t.split(',').length - 1) + Math.min(Math.floor(t.length / 100), 3);
      bump(p.parentElement, s);
      if (p.parentElement) { bump(p.parentElement.parentElement, s / 2); }
    }
    var hints = document.querySelectorAll('article, [itemprop="articleBody"], .post-content, .entry-content, .article-body, .article-content, .story-body, .post-body, main');
    for (var h = 0; h < hints.length; h++) {
      if (map.has(hints[h])) { map.set(hints[h], map.get(hints[h]) * 1.3); }
    }
    var best = null, bestScore = 0;
    for (var c = 0; c < cands.length; c++) {
      var sc = map.get(cands[c]) * (1 - linkDensity(cands[c]));
      if (sc > bestScore) { bestScore = sc; best = cands[c]; }
    }

    // 2) Kapsayıcının içindeki başlık / paragraf / liste öğelerini sırayla topla
    var root = best || document.body;
    var nodes = root.querySelectorAll('h1,h2,h3,h4,h5,h6,p,pre,li,blockquote,figcaption');
    var out = [], last = '';
    for (var k = 0; k < nodes.length; k++) {
      var el = nodes[k], tag = el.tagName;
      if (!shown(el) || bad(el, root, 50)) continue;
      if ((tag === 'LI' || tag === 'BLOCKQUOTE') && el.querySelector('p')) continue;
      var tx = txt(el);
      if (!tx) continue;
      var isHead = /^H[1-6]$/.test(tag);
      if (!isHead && tx.split(' ').length < 4) continue;
      if (tx === last) continue;
      out.push(tx); last = tx;
    }
    if (best) {
      var h1 = document.querySelector('h1');
      if (h1 && shown(h1)) {
        var ht = txt(h1);
        if (ht && out.indexOf(ht) === -1) { out.unshift(ht); }
      }
    }
    var text = out.join('\n\n');
    if (text.length < 300) {
      var all = (document.body.innerText || '').trim();
      if (all.length > text.length) { text = all; }
    }
    return result(document.title, text, false);
  } catch (e) {
    return result(document.title, (document.body && document.body.innerText) || '', false);
  }
})();
"""#

    /// Okumayı bozan işaretleri temizler: [12] gibi atıf numaraları, yumuşak tire, fazla boşluk
    static func clean(_ s: String) -> String {
        var t = s.replacingOccurrences(of: "\u{00AD}", with: "")
        t = t.replacingOccurrences(of: #"\[\d+(?:\s*[,–\-]\s*\d+)*\]"#, with: "", options: .regularExpression)
        t = t.replacingOccurrences(of: #"[ \t\x{00A0}]+"#, with: " ", options: .regularExpression)
        return t.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
