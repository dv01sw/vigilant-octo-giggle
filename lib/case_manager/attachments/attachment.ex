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
    storage = get_field(changeset, :storage)

    if storage == :local do
      changeset
      |> normalize_local_path_field(:path)
      |> normalize_local_variants()
    else
      changeset
    end
  end

  defp normalize_local_path_field(changeset, field) do
    case get_field(changeset, field) do
      nil ->
        changeset

      path ->
        case Uploads.normalize_local_attachment_path(path) do
          {:ok, normalized_path} -> put_change(changeset, field, normalized_path)
          :error -> add_error(changeset, field, "must stay within uploads storage")
        end
    end
  end

  defp normalize_local_variants(changeset) do
    case get_field(changeset, :variants) do
      nil ->
        changeset

      variants when variants == %{} ->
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

  defp normalize_variant_data(%{} = data) do
    case Map.fetch(data, "path") do
      {:ok, nil} ->
        {:ok, data}

      {:ok, path} ->
        case Uploads.normalize_local_attachment_path(path) do
          {:ok, normalized_path} -> {:ok, Map.put(data, "path", normalized_path)}
          :error -> :error
        end

      :error ->
        {:ok, data}
    end
  end

  defp normalize_variant_data(_data), do: :error
end
