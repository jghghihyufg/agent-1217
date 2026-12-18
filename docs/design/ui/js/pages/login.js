/* 登录页：提交后跳转仪表盘 */
document.querySelectorAll('form[data-toast]').forEach(function (f) {
  f.addEventListener("submit", function (e) {
    e.preventDefault();
    // 覆盖通用 toast 行为：登录成功直接进入控制台
    setTimeout(function () {
      window.location.href = "01-dashboard.html";
    }, 600);
  });
});

// 验证码点击刷新
document.querySelectorAll(".cap-img").forEach(function (cap) {
  cap.addEventListener("click", function () {
    var chars = "ABCDEFGHJKMNPQRSTUVWXYZ23456789";
    var s = "";
    for (var i = 0; i < 4; i++) s += chars[Math.floor(Math.random() * chars.length)];
    cap.textContent = s;
  });
});
