// Warns before unsaved edits in the slur form are discarded.
//
// Clicks on guarded links (sidebar contributions, Add Slur) open the
// "unsaved changes" modal instead of navigating. Full page exits (reload, tab
// close) can only use the browser's built-in `beforeunload` prompt.
const GUARDED_LINKS = "#my-contributions-list a, [data-guard-unsaved]";
const DISCARD_BUTTON = "#unsaved-changes-discard";

export const UnsavedChangesHook = {
  mounted() {
    this.dirty = false;
    this.pendingLink = null;
    this.slurId = this.el.dataset.slurId;

    this.onInput = () => (this.dirty = true);
    this.onSubmit = () => (this.dirty = false);

    this.onClick = (e) => {
      if (e.target.closest(DISCARD_BUTTON)) {
        // The modal's own phx-click hides it; resume the blocked navigation.
        const link = this.pendingLink;
        this.pendingLink = null;
        this.dirty = false;
        if (link) link.click();
        return;
      }

      const link = e.target.closest(GUARDED_LINKS);
      if (!this.dirty || !link) return;

      e.preventDefault();
      e.stopImmediatePropagation();
      this.pendingLink = link;
      this.liveSocket.execJS(this.el, this.el.dataset.showUnsavedModal);
    };

    this.onBeforeUnload = (e) => {
      if (this.dirty) e.preventDefault();
    };

    this.el.addEventListener("input", this.onInput);
    this.el.addEventListener("submit", this.onSubmit);
    // Capture phase, so this runs before LiveView handles the link click.
    document.addEventListener("click", this.onClick, true);
    window.addEventListener("beforeunload", this.onBeforeUnload);
  },

  updated() {
    // A different slur was loaded into the form, so there is nothing unsaved.
    if (this.el.dataset.slurId !== this.slurId) {
      this.slurId = this.el.dataset.slurId;
      this.dirty = false;
    }
  },

  destroyed() {
    document.removeEventListener("click", this.onClick, true);
    window.removeEventListener("beforeunload", this.onBeforeUnload);
  },
};
