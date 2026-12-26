defmodule ToreWeb.Composer do
  @moduledoc """
  The line to Tore, the same wherever he's told something. The words have its whole width, and what
  goes with them, a photo and the button that sends, stands in a row below; on a desk they're all in
  one row. At the foot of a page (`folds`) it's a single line until you write in it
  (`assets/js/composer.js`).
  """
  use ToreWeb, :html

  @doc "What may be sent along, as the kinds of files a field takes."
  @spec accepts() :: [String.t()]
  def accepts, do: ~w(.jpg .jpeg .png .pdf)

  attr :id, :string, required: true
  attr :name, :string, required: true, doc: "the name of the field with the words"
  attr :value, :string, default: nil
  attr :placeholder, :string, required: true
  attr :photo, :string, required: true, doc: "the id of the file field a tap on the camera opens"
  attr :folds, :boolean, default: false
  attr :working, :boolean, default: false, doc: "Tore is at it: Stop stands where Send was"
  attr :rest, :global, include: ~w(phx-submit phx-change)

  slot :files, doc: "what's going along, above the words"
  slot :inner_block, required: true, doc: "the file field, and whatever else goes with the form"

  def composer(assigns) do
    ~H"""
    <form
      id={@id}
      class="say"
      phx-hook="Composer"
      phx-mounted={@folds && JS.ignore_attributes("data-open")}
      data-folds={@folds}
      {@rest}
    >
      {render_slot(@files)}
      <textarea
        id={"#{@id}-words"}
        name={@name}
        rows="1"
        placeholder={@placeholder}
        aria-label={@placeholder}
        autocomplete="off"
        enterkeyhint="send"
        phx-update={@folds && "ignore"}
      >{@value}</textarea>
      <div class="say-row">
        <label
          for={@photo}
          title={gettext("Attach a photo or PDF")}
          aria-label={gettext("Attach a photo or PDF")}
          class="say-photo press"
        >
          <.icon name="ph-camera" class="size-5" />
          <b>{gettext("Photo")}</b>
        </label>
        <button
          :if={not @working}
          type="submit"
          aria-label={gettext("Send")}
          title={gettext("Send")}
          data-role="send"
          class="say-send press"
        >
          <.icon name="ph-arrow-up" class="size-5" />
        </button>
        <button
          :if={@working}
          type="button"
          phx-click="stop"
          data-role="stop"
          aria-label={gettext("Stop")}
          title={gettext("Stop")}
          class="say-send is-stop press"
        >
          <.icon name="ph-stop-fill" class="size-4" />
        </button>
      </div>
      {render_slot(@inner_block)}
    </form>
    """
  end
end
