// If you want to use Phoenix channels, run `mix help phx.gen.channel`
// to get started and then uncomment the line below.
// import "./user_socket.js"

// You can include dependencies in two ways.
//
// The simplest option is to put them in assets/vendor and
// import them using relative paths:
//
//     import "../vendor/some-package.js"
//
// Alternatively, you can `npm install some-package --prefix assets` and import
// them using a path starting with the package name:
//
//     import "some-package"
//

// Include phoenix_html to handle method=PUT/DELETE in forms and buttons.
import "phoenix_html";
// Establish Phoenix Socket and LiveView configuration.
import { Socket } from "phoenix";
import { LiveSocket } from "phoenix_live_view";
import topbar from "../vendor/topbar";
import { drawPieChart } from "./pie_chart.js";
import DateSelectorHook from "./hooks/date-selector-hook.js";
import { PieChartHook } from "./hooks/pie_chart_hook";
import { BarChartHook } from "./hooks/bar_chart_hook.js";
import { SourceBarChartHook } from "./hooks/source_bar_chart_hook.js";
import { WeeklyLineChartHook } from "./hooks/weekly_line_chart_hook.js";
import { ClusterBubbleChartHook } from "./hooks/cluster_bubble_chart_hook.js";
import { UnsavedChangesHook } from "./hooks/unsaved_changes_hook.js";

let csrfToken = document
  .querySelector("meta[name='csrf-token']")
  .getAttribute("content");

let Hooks = {};
Hooks.PieChartHook = PieChartHook;
Hooks.BarChartHook = BarChartHook
Hooks.SourceBarChartHook = SourceBarChartHook
Hooks.WeeklyLineChartHook = WeeklyLineChartHook
Hooks.DateSelector = DateSelectorHook;
Hooks.ClusterBubbleChartHook = ClusterBubbleChartHook;
Hooks.UnsavedChangesHook = UnsavedChangesHook;

let liveSocket = new LiveSocket("/live", Socket, {
  longPollFallbackMs: 2500,
  params: { _csrf_token: csrfToken },
  hooks: Hooks
});

// Show progress bar on live navigation and form submits
topbar.config({ barColors: { 0: "#29d" }, shadowColor: "rgba(0, 0, 0, .3)" });
window.addEventListener("phx:page-loading-start", (_info) => topbar.show(300));
window.addEventListener("phx:page-loading-stop", (_info) => topbar.hide());

// connect if there are any LiveViews on the page
liveSocket.connect();

// expose liveSocket on window for web console debug logs and latency simulation:
// >> liveSocket.enableDebug()
// >> liveSocket.enableLatencySim(1000)  // enabled for duration of browser session
// >> liveSocket.disableLatencySim()
window.liveSocket = liveSocket;

// Locale menu: click-toggle, keyboard focus, aria-expanded sync, click-outside close
function initLocaleMenus() {
  document.querySelectorAll("[data-locale-menu]").forEach((container) => {
    if (container._localeMenuInit) return;
    container._localeMenuInit = true;

    const btn = container.querySelector("[aria-controls]");
    if (!btn) return;
    const menuEl = document.getElementById(btn.getAttribute("aria-controls"));
    if (!menuEl) return;

    function open() {
      menuEl.classList.remove("hidden");
      btn.setAttribute("aria-expanded", "true");
    }
    function close() {
      menuEl.classList.add("hidden");
      btn.setAttribute("aria-expanded", "false");
    }

    btn.addEventListener("click", () => {
      btn.getAttribute("aria-expanded") === "true" ? close() : open();
    });
    btn.addEventListener("keydown", (e) => {
      if (e.key === "Escape") { close(); btn.focus(); }
    });
    container.addEventListener("focusout", (e) => {
      if (!container.contains(e.relatedTarget)) close();
    });
    document.addEventListener("click", (e) => {
      if (!container.contains(e.target)) close();
    }, true);
  });
}

document.addEventListener("DOMContentLoaded", initLocaleMenus);
window.addEventListener("phx:page-loading-stop", initLocaleMenus);

window.addEventListener("phx:copy", (event) => {
  let text = event.target.innerText;
  navigator.clipboard.writeText(text).then(() => {
    let copyBtn = document.getElementById("copy-button");
    copyBtn.innerHTML = "Copied! 📋";
    setTimeout(() => {
      copyBtn.innerHTML = "Copy 📋";
    }, 1000);
  });
});



