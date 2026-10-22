defmodule CaseManagerWeb.LiveMap.MarkerWindowComponent do
  use CaseManagerWeb, :live_component

  attr :live_action, :atom, required: true
  attr :marker_id_to_edit, :any, default: nil

  def render(assigns) do
    ~H"""
    <div
      id="place-marker-window"
      class="card w-100 bg-base-100 shadow-xl fixed top-1/2 left-1/2 -translate-x-1/2 -translate-y-1/2 z-50"
      phx-hook=".MarkerWindowHook"
      style={if @live_action != :marker, do: "display: none;", else: "display: block;"}
    >
      <div class="card-body">
        <h3 id="marker-window-title" class="card-title">
          Place Marker
        </h3>
        <form id="place-marker-form">
          <input type="hidden" id="marker-edit-index" value="" />
          <div class="form-control w-full mb-3">
            <label for="marker-name" class="label">
              <span class="label-text">Name</span>
            </label>
            <input
              type="text"
              id="marker-name"
              class="input input-bordered w-full"
            />
          </div>
          <div class="form-control w-full mb-3">
            <label for="marker-coords" class="label">
              <span class="label-text">Coordinates</span>
            </label>
            <input
              type="text"
              id="marker-coords"
              class="input input-bordered w-full"
              placeholder="e.g. 35.123, 12.456"
            />
            <parser-results id="parser-suggestions"></parser-results>
          </div>
          <div class="form-control w-full mb-4">
            <label class="label">
              <span class="label-text">Color</span>
            </label>
            <input type="hidden" id="marker-color" value="#FF0000" />
            <color-picker phx-update="ignore" id="marker-color-picker" for="marker-color">
            </color-picker>
          </div>
          <div class="card-actions justify-end">
            <.link patch={~p"/live-map"} class="btn" id="cancel-place-marker">
              Cancel
            </.link>
            <button
              id="marker-form-submit-btn"
              type="submit"
              class="btn btn-primary"
            >
              Place Marker
            </button>
          </div>
        </form>
      </div>

      <script :type={Phoenix.LiveView.ColocatedHook} name=".MarkerWindowHook">
        import {
          parseCoordinates,
          isCoordinatesParserSuccess,
        } from "coordinate-formats";
        import { eventBus } from "@/js/event_bus.js";

        export default {
          mounted() {
            this.form = this.el.querySelector("#place-marker-form");
            this.nameInput = this.el.querySelector("#marker-name");
            this.coordsInput = this.el.querySelector("#marker-coords");
            this.colorInput = this.el.querySelector("#marker-color");
            this.colorPicker = this.el.querySelector("#marker-color-picker");
            this.parserSuggestions = this.el.querySelector("#parser-suggestions");
            this.editIndexInput = this.el.querySelector("#marker-edit-index");

            this.userEditedCoords = false;

            this.initForm("add");

            eventBus.on("window:open", (e) => {
              if (e.detail.id === "marker") {
                this.initForm(e.detail.action, e.detail.index);
                this.el.style.display = "block";
              } else {
                this.el.style.display = "none";
              }
            });

            eventBus.on("window:close", (e) => {
              if (e.detail.id === "marker") {
                this.el.style.display = "none";
              }
            });

            this.coordsInput.addEventListener("input", (e) => {
              this.userEditedCoords = true;
              this.updateParserSuggestions(e.target.value);
            });

            this.cancelBtn = this.el.querySelector("#cancel-place-marker");
            this.cancelBtn.addEventListener("click", (e) => {
              e.preventDefault();
              this.el.style.display = "none";
              window.history.pushState(null, "", "/live-map");
            });

            this.form.addEventListener("submit", (e) => {
              e.preventDefault();
              this.handleSubmit();
            });

            this.keydownHandler = (e) => {
              if (e.key === "Escape" && this.el.style.display === "block") {
                this.cancelBtn.click();
              }
            };
            window.addEventListener("keydown", this.keydownHandler);
          },

          destroyed() {
            window.removeEventListener("keydown", this.keydownHandler);
          },

          initForm(action, index) {
            this.titleEl = this.el.querySelector("#marker-window-title");
            this.submitBtn = this.el.querySelector("#marker-form-submit-btn");

            if (action === "edit" && index !== undefined) {
              this.titleEl.textContent = "Edit Marker";
              this.submitBtn.textContent = "Save Changes";
              this.editIndexInput.value = index;

              eventBus.dispatch("marker:get_data", {
                index: parseInt(index, 10),
                callback: (markerData) => {
                  if (markerData) {
                    this.nameInput.value = markerData.label || "";
                    this.coordsInput.value = markerData.coordinatesString || `${markerData.lat}, ${markerData.lng}`;
                    this.updateParserSuggestions(this.coordsInput.value);
                    if (markerData.parserIndex !== undefined) {
                      this.parserSuggestions.selectedIndex = markerData.parserIndex;
                    }
                    this.colorPicker.setColor(markerData.color);
                  }
                }
              });
            } else {
              this.titleEl.textContent = "Place Marker";
              this.submitBtn.textContent = "Place Marker";
              this.editIndexInput.value = "";
              this.nameInput.value = "";
              this.coordsInput.value = "";
              this.parserSuggestions.parsers = [];
              this.colorPicker.setColor("#FF0000");
              this.userEditedCoords = false;
            }
          },

          updateParserSuggestions(inputValue) {
            const matchingParsers = parseCoordinates(inputValue).filter(
              isCoordinatesParserSuccess,
            );
            this.parserSuggestions.parsers = matchingParsers;
          },

          handleSubmit() {
            const name = this.nameInput.value;
            const coordsStr = this.coordsInput.value;
            const color = this.colorInput.value;
            const editIndex = this.editIndexInput.value;
            const selectedCoords = this.parserSuggestions.selectedLatLon;
            const parserIndex = this.parserSuggestions.selectedIndex;

            let coords = null;
            if (selectedCoords) {
              coords = { lat: selectedCoords.lat, lng: selectedCoords.lon };
            }

            if (coords) {
              if (editIndex !== "") {
                const payload = {
                  label: name,
                  color: color,
                  lngLat: coords,
                  parserIndex: parserIndex,
                };
                if (this.userEditedCoords) {
                  payload.coordinatesString = coordsStr;
                }
                eventBus.dispatch("marker:update", {
                  index: parseInt(editIndex, 10),
                  payload,
                });
                this.editIndexInput.value = "";
              } else {
                eventBus.dispatch("marker:add_temporary", {
                  lngLat: coords,
                  color,
                  label: name,
                  coordinatesString: coordsStr,
                  parserIndex,
                });
              }
              this.el.style.display = "none";
              this.cancelBtn.click();
            }
          }
        }
      </script>
    </div>
    """
  end
end
