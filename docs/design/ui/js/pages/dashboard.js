/* 仪表盘：内嵌 SVG 图表渲染 */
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

  function renderTrend() {
    var host = document.getElementById("chart-trend");
    if (!host) return;
    var days = ["12-12", "12-13", "12-14", "12-15", "12-16", "12-17", "12-18"];
    var ok = [980, 1120, 1050, 1310, 1420, 1280, 1520];
    var fail = [12, 8, 15, 6, 9, 18, 7];
    var token = [62, 71, 66, 84, 92, 80, 101];
    var W = 640, H = 240, L = 46, R = 14, T = 18, B = 34;
    var iw = W - L - R, ih = H - T - B;
    var maxV = 1600;

    function px(i) { return L + (i / (ok.length - 1)) * iw; }
    function py(v) { return T + ih - (v / maxV) * ih; }

    var grid = [0, 400, 800, 1200, 1600].map(function (v) {
      return '<line x1="' + L + '" y1="' + py(v) + '" x2="' + (W - R) + '" y2="' + py(v) +
        '" stroke="#DBE5F0" stroke-width="1"/>' +
        '<text x="' + (L - 8) + '" y="' + (py(v) + 4) + '" font-size="11" fill="#74889E" text-anchor="end">' + v + "</text>";
    }).join("");

    var labels = days.map(function (d, i) {
      return '<text x="' + px(i) + '" y="' + (H - 8) + '" font-size="11" fill="#74889E" text-anchor="middle">' + d + "</text>";
    }).join("");

    var okPts = ok.map(function (v, i) { return [px(i), py(v)]; });
    var failPts = fail.map(function (v, i) { return [px(i), py(v + 300)]; });
    var tokPts = token.map(function (v, i) { return [px(i), py(v * 10)]; });

    var area = smoothPath(okPts) +
      " L" + px(ok.length - 1) + " " + py(0) + " L" + px(0) + " " + py(0) + " Z";

    var dots = okPts.map(function (p) {
      return '<circle cx="' + p[0] + '" cy="' + p[1] + '" r="3.2" fill="#2E5E9E" stroke="#fff" stroke-width="1.5"/>';
    }).join("");

    host.innerHTML =
      '<svg viewBox="0 0 ' + W + " " + H + '" role="img" aria-label="近 7 日调用量趋势">' +
      '<defs><linearGradient id="gOk" x1="0" y1="0" x2="0" y2="1">' +
      '<stop offset="0" stop-color="#2E5E9E" stop-opacity=".22"/>' +
      '<stop offset="1" stop-color="#2E5E9E" stop-opacity="0"/>' +
      "</linearGradient></defs>" +
      grid + labels +
      '<path d="' + area + '" fill="url(#gOk)"/>' +
      '<path d="' + smoothPath(okPts) + '" fill="none" stroke="#2E5E9E" stroke-width="2.4"/>' +
      '<path d="' + smoothPath(failPts) + '" fill="none" stroke="#C3D3E4" stroke-width="1.8"/>' +
      '<path d="' + smoothPath(tokPts) + '" fill="none" stroke="#6FA8DC" stroke-width="1.6" stroke-dasharray="5 4"/>' +
      dots +
      "</svg>";
  }

  function renderShare() {
    var host = document.getElementById("chart-share");
    if (!host) return;
    var data = [
      { name: "Agent 调用", v: 42, c: "c1", href: "08-analytics.html" },
      { name: "知识库检索", v: 27, c: "c2", href: "05-knowledge.html" },
      { name: "工具执行", v: 19, c: "c3", href: "06-tools.html" },
      { name: "模型直调", v: 12, c: "c4", href: "03-models.html" }
    ];
    host.innerHTML = data.map(function (d) {
      return (
        '<div class="share-item">' +
        '<div class="row"><b>' + d.name + "</b><span>" + d.v + '%</span></div>' +
        '<div class="bar"><i class="' + d.c + '" style="--w:' + d.v + '%"></i></div>' +
        '<a class="go" href="' + d.href + '">进入模块 ›</a>' +
        "</div>"
      );
    }).join("");
  }

  document.addEventListener("DOMContentLoaded", function () {
    renderTrend();
    renderShare();
  });
})();
