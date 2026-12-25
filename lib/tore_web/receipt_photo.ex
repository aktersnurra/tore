defmodule ToreWeb.ReceiptPhoto do
  @moduledoc """
  A photo or PDF of a receipt, sent to pi from a screen: the shop in the kitchen, or Inköp. pi logs
  it (`log_receipt`) and ticks off what it bought, and what it says comes back to the screen
  through `ToreWeb.PiReply`, which the screen must have started.
  """

  use Gettext, backend: ToreWeb.Gettext

  import Phoenix.LiveView

  @doc "Lets the screen take a receipt as the `:receipt_photo` upload; `progress` calls `read/2`."
  def allow(socket, progress) do
    allow_upload(socket, :receipt_photo,
      # What the model reads; an iPhone's camera sends JPEG to a web page, not HEIC. A PDF (a
      # receipt a shop mailed) goes as pictures of its pages.
      accept: ~w(.jpg .jpeg .png .webp .pdf),
      max_entries: 1,
      max_file_size: 10_000_000,
      auto_upload: true,
      progress: progress
    )
  end

  @doc "Once the file is here, has pi read it."
  @spec read(Phoenix.LiveView.Socket.t(), Phoenix.LiveView.UploadEntry.t()) ::
          {:asked | :waiting, Phoenix.LiveView.Socket.t()}
  def read(socket, %{done?: false}), do: {:waiting, socket}

  def read(socket, entry) do
    {mime, bytes} =
      consume_uploaded_entry(socket, entry, fn %{path: path} ->
        # Some browsers leave the type empty; the name the upload accepted says it.
        {:ok, {MIME.from_path(entry.client_name), File.read!(path)}}
      end)

    images = if Tore.Pdf.pdf?(bytes), do: Tore.Pdf.pages(bytes), else: {:ok, [{mime, bytes}]}

    case images do
      {:ok, images} ->
        {:asked,
         ToreWeb.PiReply.ask(
           socket,
           "From the Shop screen: a receipt, as a photo or the pages of a PDF. Log it, then " <>
             "check_off what it bought from this week's list.",
           gettext("Reading the receipt…"),
           images: images
         )}

      {:error, _reason} ->
        {:waiting,
         put_flash(socket, :error, gettext("Tore couldn't open that PDF. Try a photo of it."))}
    end
  end
end
