/* 统计分析：双图表（柱状趋势 + 环形分布） */
(function () {
  function smoothPath(pts) {
    return pts.map(function (p, i) {
      var x = p[0], y = p[1];
      if (i === 0) return "M" + x + " " + y;
      var px = pts[i - 1];
      var mx = (px[0] + x) / 2;
      return "C" + mx + " " + px[1] + " " + mx + " " + y + " " + x + " " + y;
    }).join(" ");
  }

  function daily() {
    var host = document.getElementById("chart-daily");
    if (!host) return;
    var days = ["12-12", "12-13", "12-14", "12-15", "12-16", "12-17", "12-18"];
    var calls = [980, 1120, 1050, 1310, 1420, 1280, 1520];
    var tokens = [62, 71, 66, 84, 92, 80, 101];
    var W = 640, H = 260, L = 50, R = 46, T = 20, B = 34;
    var iw = W - L - R, ih = H - T - B, maxC = 1600;
    function px(i) { return L + (i + 0.5) / calls.length * iw; }
    function py(v) { return T + ih - (v / maxC) * ih; }
    var barW = iw / calls.length * 0.46;

    var grid = [0, 400, 800, 1200, 1600].map(function (v) {
      return '<line x1="' + L + '" y1="' + py(v) + '" x2="' + (W - R) + '" y2="' + py(v) +
        '" stroke="#DBE5F0"/><text x="' + (L - 8) + '" y="' + (py(v) + 4) +
        '" font-size="11" fill="#74889E" text-anchor="end">' + v + "</text>";
    }).join("");
    var labels = days.map(function (d, i) {
      return '<text x="' + px(i) + '" y="' + (H - 10) + '" font-size="11" fill="#74889E" text-anchor="middle">' + d + "</text>";
    }).join("");
    var bars = calls.map(function (v, i) {
      return '<rect x="' + (px(i) - barW / 2) + '" y="' + py(v) + '" width="' + barW +
        '" height="' + (py(0) - py(v)) + '" rx="3" fill="#2E5E9E" opacity="' + (0.55 + i * 0.06) + '"/>';
    }).join("");
    var tPts = tokens.map(function (v, i) { return [px(i), py(v * 10)]; });

    host.innerHTML =
      '<svg viewBox="0 0 ' + W + " " + H + '">' +
      grid + labels + bars +
      '<path d="' + smoothPath(tPts) + '" fill="none" stroke="#6FA8DC" stroke-width="2.2"/>' +
      tPts.map(function (p) { return '<circle cx="' + p[0] + '" cy="' + p[1] + '" r="3" fill="#6FA8DC" stroke="#fff" stroke-width="1.5"/>'; }).join("") +
      "</svg>";
  }

  function donut() {
    var host = document.getElementById("chart-models");
    var lg = document.getElementById("legend-models");
    if (!host) return;
    var data = [
      { n: "deepseek-v3", v: 38, c: "#2E5E9E" },
      { n: "claude-sonnet-5.5", v: 27, c: "#6FA8DC" },
      { n: "gpt-5.2-codex", v: 19, c: "#6FA8DC" },
      { n: "glm-4-flash", v: 10, c: "#9DB4CC" },
      { n: "qwen3 系列", v: 6, c: "#C3D3E4" }
    ];
    var cx = 120, cy = 120, r = 92, r0 = 60;
    var acc = 0;
    var segs = data.map(function (d) {
      var a0 = (acc / 100) * Math.PI * 2 - Math.PI / 2;
      acc += d.v;
      var a1 = (acc / 100) * Math.PI * 2 - Math.PI / 2;
      var large = d.v > 50 ? 1 : 0;
      function P(a, rr) { return [cx + rr * Math.cos(a), cy + rr * Math.sin(a)]; }
      var o = P(a0, r), o1 = P(a1, r), i0 = P(a0, r0), i1 = P(a1, r0);
      return '<path d="M' + o + " A" + r + " " + r + " 0 " + large + " 1 " + o1 +
        " L" + i1 + " A" + r0 + " " + r0 + " 0 " + large + " 0 " + i0 + 'Z" fill="' + d.c + '"/>';
    }).join("");
    host.innerHTML =
      '<svg viewBox="0 0 240 240" style="max-width:240px;margin:0 auto">' + segs +
      '<circle cx="' + cx + '" cy="' + cy + '" r="' + (r0 - 2) + '" fill="#fff"/>' +
      '<text x="' + cx + '" y="' + (cy - 4) + '" text-anchor="middle" font-size="24" font-weight="700" fill="#1E2D40">61.8 万</text>' +
      '<text x="' + cx + '" y="' + (cy + 18) + '" text-anchor="middle" font-size="12" fill="#74889E">Token · 近 7 日</text>' +
      "</svg>";
    if (lg) {
      lg.innerHTML = data.map(function (d) {
        return '<span><i style="background:' + d.c + '"></i>' + d.n + " · " + d.v + "%</span>";
      }).join("");
    }
  }

  document.addEventListener("DOMContentLoaded", function () {
    daily();
    donut();
  });
})();
