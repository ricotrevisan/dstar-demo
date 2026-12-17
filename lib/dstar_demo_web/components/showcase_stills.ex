defmodule DstarDemoWeb.ShowcaseStills do
  @moduledoc """
  The drawings `/showcase` puts beside a demo it does not run in place: one
  small picture of each thing, made of the same markup vocabulary as the
  demos, with the strings and ids the real pages use.

  They are illustrations, so they are hidden from assistive technology; the
  entry's own heading and link say what the demo is. A demo that moves to the
  X-ray layout can run on the index instead (see `ShowcasePage`), and its
  drawing goes away.
  """
  use Phoenix.Component

  @doc "The drawing for the demo at `path`."
  attr :path, :string, required: true

  def still(%{path: "/commands"} = assigns) do
    ~H"""
    <div class="sk sk-form">
      <p class="sk-label">Email</p>
      <p class="sk-input is-bad">ada@personal.test<i></i></p>
      <p class="sk-msg is-bad">Use an @example.com email</p>
      <p class="sk-label">First name</p>
      <p class="sk-input">Ada</p>
      <p class="sk-msg">First name is set</p>
      <p class="sk-foot"><code>2/3 valid</code> checked 240 ms after the last key</p>
    </div>
    """
  end

  def still(%{path: "/collections"} = assigns) do
    ~H"""
    <div class="sk sk-tabs">
      <div class="sk-tab">
        <p class="sk-tab-bar">Tab 1 <code>filter: all</code></p>
        <p class="sk-row"><span>Ship collection nudge</span> <code>done</code></p>
        <p class="sk-row is-hot"><span>Verify signal contract</span> <code>active</code></p>
        <p class="sk-row"><span>Review edge deployment</span> <code>queued</code></p>
      </div>
      <div class="sk-tab">
        <p class="sk-tab-bar">Tab 2 <code>filter: active</code></p>
        <p class="sk-row is-hot"><span>Verify signal contract</span> <code>active</code></p>
        <p class="sk-foot">“Start” was pressed in tab 1. Tab 2 reloaded its own filter.</p>
      </div>
    </div>
    """
  end

  def still(%{path: "/presence"} = assigns) do
    ~H"""
    <div class="sk sk-room">
      <p class="sk-count"><b>4</b> here now</p>
      <ol class="sk-people">
        <li class="is-you">You</li>
        <li>Camina</li>
        <li class="is-ping">Naomi</li>
        <li class="is-new">Amos</li>
      </ol>
      <ul class="sk-activity">
        <li><i></i> Amos joined the room</li>
        <li><i></i> Naomi pinged the room</li>
      </ul>
    </div>
    """
  end

  def still(%{path: "/patch-lab"} = assigns) do
    ~H"""
    <div class="sk sk-lab">
      <p class="sk-mode">before</p>
      <div class="sk-node">
        <p><b>Target node</b> <code>#lab-target</code></p>
        <p class="sk-mode">prepend</p>
        <p class="sk-row"><span>Seed row</span> <code>#patch-list</code></p>
        <p class="sk-mode">append</p>
      </div>
      <p class="sk-mode">after</p>
      <p class="sk-row is-gone"><span>Remove mode deletes this note.</span> <code>remove</code></p>
    </div>
    """
  end

  def still(%{path: "/signals"} = assigns) do
    ~H"""
    <div class="sk sk-signals">
      <div>
        <p class="sk-label">Draft</p>
        <p class="sk-input">second-note<i></i></p>
        <p class="sk-msg">team · open · Draft: second-note</p>
        <p class="sk-foot">No request yet. The browser is holding all of it.</p>
      </div>
      <pre><code>{~s|{\n  "scope": "team",\n  "filter": "open",\n  "draft": "second-note"\n}|}</code></pre>
    </div>
    """
  end

  def still(%{path: "/components"} = assigns) do
    ~H"""
    <div class="sk sk-component">
      <p class="sk-frame-tag"><code>ComponentStage</code></p>
      <p class="sk-kinds">
        <span class="is-on">Profile</span><span>Timeline</span><span>Deploy</span>
      </p>
      <p class="sk-card">
        <b>Ada Lovelace</b> <span>rendered by the component, 3 times so far</span>
      </p>
      <p class="sk-foot"><code>POST /ds/ComponentStage/profile</code></p>
    </div>
    """
  end

  def still(%{path: "/scripts"} = assigns) do
    ~H"""
    <div class="sk sk-scripts">
      <p><code>redirect(conn, "/saved")</code> <span>the browser goes there</span></p>
      <p><code>execute_script(conn, "…focus()")</code> <span>runs once, then is inert</span></p>
      <p><code>console_log(conn, "saved")</code> <span>a line in the console</span></p>
    </div>
    """
  end

  def still(%{path: "/auth"} = assigns) do
    ~H"""
    <div class="sk sk-auth">
      <ul>
        <li><code>GET /settings</code></li>
        <li><code>POST /settings/_event/:event</code></li>
        <li><code>POST /settings</code> <span>the stream</span></li>
        <li><code>POST /ds/:module/:event</code></li>
      </ul>
      <p class="sk-gate"><code>:require_authenticated_user</code></p>
      <p class="sk-page">SettingsPage</p>
    </div>
    """
  end
end
