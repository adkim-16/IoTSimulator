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
// If you have dependencies that try to import CSS, esbuild will generate a separate `app.css` file.
// To load it, simply add a second `<link>` to your `root.html.heex` file.

// Include phoenix_html to handle method=PUT/DELETE in forms and buttons.
// Load directly from served static assets so the browser can resolve imports without a bundler
// Load Phoenix libs directly served from deps via Plug.Static
// Include phoenix_html to handle method=PUT/DELETE in forms and buttons.
import "../vendor/phoenix_html.js"

// Establish Phoenix Socket and LiveView configuration.
import {Socket} from "../vendor/phoenix.mjs"
import {LiveSocket} from "../vendor/phoenix_live_view.esm.js"

const csrfToken = document.querySelector("meta[name='csrf-token']").getAttribute("content")
const liveSocket = new LiveSocket("/live", Socket, {
  longPollFallbackMs: 2500,
  params: {_csrf_token: csrfToken},
  hooks: {
    PageVisibility: {
      mounted() {
        this.handleVisibilityChange = () => {
          const isVisible = !document.hidden
          this.pushEvent("page_visibility_change", {visible: isVisible})
        }
        document.addEventListener("visibilitychange", this.handleVisibilityChange)
        // Send initial visibility state
        this.handleVisibilityChange()
      },
      destroyed() {
        if (this.handleVisibilityChange) {
          document.removeEventListener("visibilitychange", this.handleVisibilityChange)
        }
      }
    }
  }
})

liveSocket.connect()
window.liveSocket = liveSocket

if (typeof process !== "undefined" && process.env && process.env.NODE_ENV === "development") {
  window.addEventListener("phx:live_reload:attached", ({detail: reloader}) => {
    reloader.enableServerLogs()

    let keyDown
    window.addEventListener("keydown", e => keyDown = e.key)
    window.addEventListener("keyup", e => keyDown = null)
    window.addEventListener("click", e => {
      if(keyDown === "c"){
        e.preventDefault()
        e.stopImmediatePropagation()
        reloader.openEditorAtCaller(e.target)
      } else if(keyDown === "d"){
        e.preventDefault()
        e.stopImmediatePropagation()
        reloader.openEditorAtDef(e.target)
      }
    }, true)

    window.liveReloader = reloader
  })
}

