defmodule CaseManagerWeb.LiveMap.PlaybackComponent do
  use CaseManagerWeb, :html

  def render_playback(assigns) do
    ~H"""
    <div
      id="playback-container"
      class="fixed bottom-2 left-1/2 transform -translate-x-1/2 w-[57%] bg-white/80 p-2 rounded text-sm shadow dark:bg-gray-800/80 dark:text-white flex items-center gap-4 z-20 hidden"
      phx-hook="WindowTool"
      data-tool-id="playback"
    >
      <button
        id="play-pause-btn"
        class="w-8 h-8 flex items-center justify-center text-lg rounded-full hover:bg-gray-200 dark:hover:bg-gray-700"
        title="Play/Pause"
      >
        <span class="mdi mdi-play"></span>
        <span class="sr-only">Play/Pause</span>
      </button>
      <div class="flex-grow flex flex-col items-center">
        <input
          type="range"
          id="time-slider"
          class="w-full h-2 bg-gray-200 rounded-lg appearance-none cursor-pointer dark:bg-gray-700"
        />
        <div id="current-time-display" class="text-center text-xs mt-1 tabular-nums"></div>
      </div>
    </div>
    """
  end
end
