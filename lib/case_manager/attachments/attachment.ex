defmodule CaseManager.Attachments.Attachment do
  use Ecto.Schema
  import Ecto.Changeset
  alias CaseManager.Uploads

  schema "attachment" do
    field :path, :string
    field :original_filename, :string
    field :storage, Ecto.Enum, values: [:local, :s3], default: :local
    field :content_type, :string
    field :width, :integer
    field :height, :integer
    field :variants, :map, default: %{}
    timestamps(type: :utc_datetime)
  end

  @doc false
  def changeset(attachment, attrs) do
    attachment
    |> cast(attrs, [
      :path,
      :original_filename,
      :storage,
      :content_type,
      :width,
      :height,
      :variants
    ])
    |> validate_required([:path, :storage])
    |> normalize_local_paths()
  end

  defp normalize_local_paths(changeset) do
    if get_field(changeset, :storage) == :local do
      changeset
      |> normalize_local_path()
      |> normalize_local_variants()
    else
      changeset
    end
  end

  defp normalize_local_path(changeset) do
    with path when not is_nil(path) <- get_field(changeset, :path),
         {:ok, normalized_path} <- Uploads.normalize_local_attachment_path(path) do
      put_change(changeset, :path, normalized_path)
    else
      nil -> changeset
      :error -> add_error(changeset, :path, "must stay within uploads storage")
    end
  end

  defp normalize_local_variants(changeset) do
    case get_field(changeset, :variants) do
      variants when variants in [nil, %{}] ->
        changeset

      variants when is_map(variants) ->
        case normalize_variants(variants) do
          {:ok, normalized_variants} -> put_change(changeset, :variants, normalized_variants)
          :error -> add_error(changeset, :variants, "contains an unsafe local path")
        end

      _other ->
        add_error(changeset, :variants, "must be a map")
    end
  end

  defp normalize_variants(variants) do
    Enum.reduce_while(variants, {:ok, %{}}, fn {name, data}, {:ok, acc} ->
      case normalize_variant_data(data) do
        {:ok, normalized_data} -> {:cont, {:ok, Map.put(acc, name, normalized_data)}}
        :error -> {:halt, :error}
      end
    end)
  end

  defp normalize_variant_data(%{"path" => path} = data) when not is_nil(path) do
    with {:ok, normalized_path} <- Uploads.normalize_local_attachment_path(path) do
      {:ok, Map.put(data, "path", normalized_path)}
    end
  end

  defp normalize_variant_data(%{} = data), do: {:ok, data}
  defp normalize_variant_data(_data), do: :error
end
