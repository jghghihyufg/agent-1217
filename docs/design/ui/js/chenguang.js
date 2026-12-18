/* =============================================================
   辰光 Agent 平台 · 共享脚本
   布局注入（侧边栏/顶栏）、SVG 图标、通用交互
   ============================================================= */
(function () {
  "use strict";

  /* ---------- 图标库（stroke 风格，currentColor） ---------- */
  var ICONS = {
    dashboard: '<rect x="3" y="3" width="7" height="7" rx="1.5"/><rect x="14" y="3" width="7" height="7" rx="1.5"/><rect x="3" y="14" width="7" height="7" rx="1.5"/><rect x="14" y="14" width="7" height="7" rx="1.5"/>',
    agents: '<path d="M12 2v3"/><circle cx="12" cy="9" r="4"/><path d="M5 21c.8-3.4 3.6-5.5 7-5.5s6.2 2.1 7 5.5"/><path d="M8.5 9h.01M15.5 9h.01"/>',
    models: '<circle cx="5.5" cy="12" r="2.2"/><circle cx="18.5" cy="6" r="2.2"/><circle cx="18.5" cy="18" r="2.2"/><path d="M7.5 11l8-4M7.5 13l8 4"/>',
    prompts: '<path d="M4 6h16M4 10h10"/><path d="M13 14l4 4 4-4"/><path d="M21 18v-8h-8"/>',
    knowledge: '<path d="M12 3l8 4.5v9L12 21l-8-4.5v-9L12 3z"/><path d="M12 12l8-4.5M12 12v9M12 12L4 7.5"/>',
    tools: '<path d="M14.5 6.5a4 4 0 0 0-5.6 4.6L3 17l4 4 5.9-5.9a4 4 0 0 0 4.6-5.6l-2.9 2.9-2.5-.6-.6-2.5 3-2.8z"/>',
    chat: '<path d="M21 12a8 8 0 0 1-8 8H4l1.7-3.4A8 8 0 1 1 21 12z"/><path d="M9 12h.01M13 12h.01M17 12h.01"/>',
    analytics: '<path d="M4 20V10M9.5 20V4M15 20v-8M20.5 20V7"/>',
    system: '<circle cx="12" cy="12" r="3.2"/><path d="M12 2.5v2.8M12 18.7v2.8M2.5 12h2.8M18.7 12h2.8M5.3 5.3l2 2M16.7 16.7l2 2M18.7 5.3l-2 2M7.3 16.7l-2 2"/>',
    plus: '<path d="M12 5v14M5 12h14"/>',
    search: '<circle cx="11" cy="11" r="7"/><path d="M21 21l-4.3-4.3"/>',
    bell: '<path d="M6 8.5a6 6 0 1 1 12 0c0 5 2 6.5 2 6.5H4S6 13.5 6 8.5z"/><path d="M10 19a2.2 2.2 0 0 0 4 0"/>',
    settings: '<circle cx="12" cy="12" r="3"/><path d="M19 12a7 7 0 0 0-.1-1.2l2-1.5-2-3.4-2.3 1a7 7 0 0 0-2-1.2L14.2 3h-4l-.4 2.5a7 7 0 0 0-2 1.2l-2.3-1-2 3.4 2 1.5A7 7 0 0 0 5 13c0 .4 0 .8.1 1.2l-2 1.5 2 3.4 2.3-1a7 7 0 0 0 2 1.2l.4 2.5h4l.4-2.5a7 7 0 0 0 2-1.2l2.3 1 2-3.4-2-1.5c.1-.4.1-.8.1-1.2z"/>',
    play: '<path d="M7 5l12 7-12 7V5z"/>',
    stop: '<rect x="6" y="6" width="12" height="12" rx="2"/>',
    edit: '<path d="M17 3l4 4L8 20H4v-4L17 3z"/>',
    trash: '<path d="M4 7h16M9 7V4h6v3M6 7l1 13h10l1-13"/>',
    copy: '<rect x="9" y="9" width="11" height="11" rx="2"/><path d="M5 15V5a2 2 0 0 1 2-2h10"/>',
    check: '<path d="M4 12.5l5 5L20 6.5"/>',
    x: '<path d="M6 6l12 12M18 6L6 18"/>',
    clock: '<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3.5 2"/>',
    doc: '<path d="M6 2.5h8L19 7.5v14H6v-19z"/><path d="M14 2.5v5h5"/>',
    upload: '<path d="M12 16V4M7 9l5-5 5 5"/><path d="M4 20h16"/>',
    user: '<circle cx="12" cy="8" r="4"/><path d="M4 21c.9-3.7 4-5.7 8-5.7s7.1 2 8 5.7"/>',
    shield: '<path d="M12 2.5l7.5 3v6c0 4.6-3.2 8-7.5 10-4.3-2-7.5-5.4-7.5-10v-3l7.5-3z"/>',
    server: '<rect x="3" y="4" width="18" height="7" rx="1.5"/><rect x="3" y="13" width="18" height="7" rx="1.5"/><path d="M7 7.5h.01M7 16.5h.01"/>',
    bolt: '<path d="M13 2L4.5 13.5H11L10 22l8.5-11.5H12L13 2z"/>',
    download: '<path d="M12 4v12M7 11l5 5 5-5"/><path d="M4 20h16"/>',
    arrow: '<path d="M5 12h14M13 6l6 6-6 6"/>',
    filter: '<path d="M4 5h16l-6 7.5V19l-4 2v-8.5L4 5z"/>',
    refresh: '<path d="M20 12a8 8 0 1 1-2.3-5.6M20 4v4h-4"/>',
    book: '<path d="M4 5.5A2.5 2.5 0 0 1 6.5 3H20v15.5H6.5A2.5 2.5 0 0 0 4 21V5.5z"/><path d="M4 18.5A2.5 2.5 0 0 1 6.5 16H20"/>',
    key: '<circle cx="8" cy="14" r="4"/><path d="M11 11l9 9M16 16l3-3M18.5 13.5l2.5 2.5"/>'
  };

  function icon(name, cls) {
    return '<svg class="ic ' + (cls || "") + '" viewBox="0 0 24 24" aria-hidden="true">' +
      (ICONS[name] || ICONS.doc) + "</svg>";
  }

  /* ---------- 导航配置 ---------- */
  var NAV = [
    {
      group: "概览",
      items: [
        { key: "dashboard", label: "仪表盘", icon: "dashboard", href: "01-dashboard.html" }
      ]
    },
    {
      group: "智能体",
      items: [
        { key: "agents", label: "Agent 管理", icon: "agents", href: "02-agents.html" },
        { key: "models", label: "模型管理", icon: "models", href: "03-models.html" },
        { key: "prompts", label: "Prompt 管理", icon: "prompts", href: "04-prompts.html" }
      ]
    },
    {
      group: "知识与工具",
      items: [
        { key: "knowledge", label: "知识库", icon: "knowledge", href: "05-knowledge.html" },
        { key: "tools", label: "工具编排", icon: "tools", href: "06-tools.html" }
      ]
    },
    {
      group: "运行",
      items: [
        { key: "conversations", label: "会话记录", icon: "chat", href: "07-conversations.html" },
        { key: "analytics", label: "统计分析", icon: "analytics", href: "08-analytics.html" }
      ]
    },
    {
      group: "系统",
      items: [
        { key: "system", label: "系统管理", icon: "system", href: "09-system.html" },
        { key: "settings", label: "参数配置", icon: "settings", href: "10-settings.html" }
      ]
    }
  ];

  /* ---------- 侧边栏 / 顶栏渲染 ---------- */
  function renderChrome() {
    var page = document.body.dataset.page || "dashboard";
    var crumbs = document.body.dataset.crumb;
    var title = document.body.dataset.title || "辰光 Agent 平台";

    var navHtml = NAV.map(function (g) {
      var items = g.items
        .map(function (it) {
          var active = it.key === page ? " active" : "";
          return (
            '<a class="nav-item' + active + '" href="' + it.href + '">' +
            icon(it.icon) +
            "<span>" + it.label + "</span>" +
            (it.badge ? '<span class="nav-badge">' + it.badge + "</span>" : "") +
            "</a>"
          );
        })
        .join("");
      return (
        '<nav class="nav-group" aria-label="' + g.group + '">' +
        '<div class="nav-title">' + g.group.toUpperCase() + "</div>" +
        items +
        "</nav>"
      );
    }).join("");

    var sidebar = document.getElementById("sidebar-slot");
    if (sidebar) {
      sidebar.className = "sidebar";
      sidebar.innerHTML =
        '<a class="brand" href="01-dashboard.html">' +
        '<span class="logo">辰</span>' +
        '<span class="name">辰光 Agent<small>ENTERPRISE CONSOLE</small></span></a>' +
        '<div class="nav">' + navHtml + "</div>" +
        '<div class="side-foot"><span class="avatar">A</span>' +
        '<div class="who"><b>admin</b><span>超级管理员 · 在线</span></div></div>';
    }

    var top = document.getElementById("topbar-slot");
    if (top) {
      var crumbParts = crumbs
        ? crumbs
            .split("|")
            .map(function (c, i, a) {
              return (
                (i < a.length - 1
                  ? '<a href="01-dashboard.html">' + c + "</a>"
                  : '<span class="cur">' + c + "</span>") +
                (i < a.length - 1 ? '<span class="sep">›</span>' : "")
              );
            })
            .join("")
        : "";
      top.className = "topbar";
      top.innerHTML =
        '<div class="crumb">' + crumbParts + "</div>" +
        '<div class="spacer"></div>' +
        '<div class="searchbox">' + icon("search", "sm") +
        '<input type="text" placeholder="全局搜索 Agent / 文档 / 工具…" aria-label="全局搜索"></div>' +
        '<div class="top-icon" role="button" title="通知">' + icon("bell") + '<span class="dot"></span></div>' +
        '<div class="top-icon" role="button" title="设置">' + icon("settings") + "</div>" +
        '<div class="top-user"><span class="avatar sm">A</span>' +
        '<div class="who"><b>admin</b><span>管理员</span></div></div>';
    }
  }

  /* ---------- 通用交互 ---------- */
  // 取 scope 内"顶层" pane（中间不隔其他 .pane 的那些），避免误隐藏嵌套 tab 面板
  function topLevelPanes(scope) {
    return Array.from(scope.querySelectorAll(".pane")).filter(function (p) {
      var el = p.parentElement;
      while (el && el !== scope) {
        if (el.classList.contains("pane")) return false;
        el = el.parentElement;
      }
      return true;
    });
  }

  function bindCommon() {
    // Tabs
    document.querySelectorAll(".tabs").forEach(function (bar) {
      bar.querySelectorAll(".tab").forEach(function (t) {
        t.addEventListener("click", function () {
          bar.querySelectorAll(".tab").forEach(function (o) {
            o.classList.remove("on");
            o.setAttribute("aria-selected", "false");
          });
          t.classList.add("on");
          t.setAttribute("aria-selected", "true");
          var paneId = t.dataset.pane;
          if (paneId) {
            var scope = t.closest(".pane") || t.closest("[data-pane-scope]") || bar.parentElement;
            topLevelPanes(scope).forEach(function (p) {
              p.hidden = p.id !== paneId;
            });
          }
        });
      });
    });

    // 筛选 chip
    document.querySelectorAll(".chip-row").forEach(function (row) {
      row.querySelectorAll(".fchip").forEach(function (c) {
        c.addEventListener("click", function () {
          row.querySelectorAll(".fchip").forEach(function (o) {
            o.classList.remove("on");
          });
          c.classList.add("on");
          window.__toast('已切换筛选：' + c.textContent.trim());
        });
      });
    });

    // 表格行 → 详情
    document.querySelectorAll('tr[data-detail]').forEach(function (row) {
      row.addEventListener("click", function (e) {
        if (e.target.closest("button") || e.target.closest("a")) return;
        var id = row.dataset.detail;
        var target = document.querySelector('[data-pane="' + id + '"]');
        if (!target) return;
        var scope = target.closest("[data-pane-scope]") || document;
        topLevelPanes(scope).forEach(function (p) {
          p.hidden = p !== target;
        });
        if (target.scrollIntoView) target.scrollIntoView({ behavior: "smooth", block: "start" });
      });
    });

    // 卡片/条目 → 切换 pane（data-goto / data-go-back）
    document.querySelectorAll("[data-goto]").forEach(function (c) {
      c.addEventListener("click", function () {
        var id = c.dataset.goto;
        var target = document.querySelector('[data-pane="' + id + '"]');
        if (!target) return;
        var scope = target.closest("[data-pane-scope]") || document;
        topLevelPanes(scope).forEach(function (p) {
          p.hidden = p !== target;
        });
        target.scrollIntoView({ behavior: "smooth", block: "start" });
      });
    });
    document.querySelectorAll("[data-go-back]").forEach(function (b) {
      b.addEventListener("click", function (e) {
        e.preventDefault();
        var id = b.dataset.goBack;
        var target = document.querySelector('[data-pane="' + id + '"]');
        if (!target) return;
        var scope = target.closest("[data-pane-scope]") || document;
        topLevelPanes(scope).forEach(function (p) {
          p.hidden = p !== target;
        });
        window.scrollTo(0, 0);
      });
    });

    // 会话条目切换（07 页）
    document.querySelectorAll("[data-open]").forEach(function (row) {
      row.addEventListener("click", function () {
        var id = row.dataset.open;
        document.querySelectorAll(".conv-chat").forEach(function (p) {
          p.hidden = p.id !== id;
        });
        document.querySelectorAll("[data-open]").forEach(function (o) {
          o.classList.toggle("on", o === row);
        });
      });
    });

    // 点击触发 toast（原型级操作反馈）
    document.querySelectorAll("[data-toast-click]").forEach(function (b) {
      b.addEventListener("click", function (e) {
        if (b.tagName === "A") e.preventDefault();
        var veil = b.closest(".modal-veil");
        if (veil) veil.hidden = true;
        window.__toast(b.dataset.toastClick);
      });
    });

    // 页面跳转（data-go-to）
    document.querySelectorAll("[data-go-to]").forEach(function (a) {
      a.addEventListener("click", function () {
        window.location.href = a.dataset.goTo;
      });
    });

    // 模态框（hidden 属性）
    document.querySelectorAll("[data-modal-open]").forEach(function (btn) {
      btn.addEventListener("click", function () {
        var m = document.getElementById(btn.dataset.modalOpen);
        if (m) m.hidden = false;
      });
    });
    document.querySelectorAll(".modal-veil").forEach(function (v) {
      v.addEventListener("click", function (e) {
        if (e.target === v || e.target.closest("[data-modal-close]")) v.hidden = true;
      });
    });

    // 表单 → toast
    document.querySelectorAll('form[data-toast]').forEach(function (f) {
      f.addEventListener("submit", function (e) {
        e.preventDefault();
        document.querySelectorAll(".modal-veil").forEach(function (v) {
          v.hidden = true;
        });
        window.__toast(f.dataset.toast || "已保存");
      });
    });

    // 侧边折叠（可选）
    var toggle = document.getElementById("sidebar-toggle");
    if (toggle) {
      toggle.addEventListener("click", function () {
        document.body.classList.toggle("sidebar-collapsed");
      });
    }
  }

  /* ---------- Toast ---------- */
  function toast(msg) {
    var t = document.createElement("div");
    t.className = "toast";
    t.innerHTML = icon("check", "sm") + "<span>" + msg + "</span>";
    document.body.appendChild(t);
    setTimeout(function () {
      t.style.transition = "opacity .4s";
      t.style.opacity = "0";
      setTimeout(function () {
        t.remove();
      }, 400);
    }, 2200);
  }

  document.addEventListener("DOMContentLoaded", function () {
    renderChrome();
    bindCommon();
  });

  window.ChenguangUI = { icon: icon, toast: toast };
  window.__toast = toast;
})();
