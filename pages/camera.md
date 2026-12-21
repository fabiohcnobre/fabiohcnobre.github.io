---
layout: default_page
language: pt-br
permalink: /camera
title: Câmera Ao Vivo - Poços de Caldas
description: Acompanhe uma vista ao vivo de Poços de Caldas através da câmera.
image: https://fabiohcnobre.dev.br/assets/img/logo2.png
---

<section id="camera">
  <div class="user-details">
    <h1>Câmera Ao Vivo - Poços de Caldas</h1>
    <p>Uma vista ao vivo da cidade de Poços de Caldas, direto de uma câmera própria.</p>
  </div>

  <div class="user-details" style="margin-top: 20px;">
    <div id="camera-player-wrapper" style="max-width: 900px; margin: 0 auto; position: relative; background: #000; border-radius: 8px; overflow: hidden; aspect-ratio: 16 / 9;">
      <video id="camera-stream" style="width: 100%; height: 100%; display: none;" controls autoplay muted playsinline></video>
      <div id="camera-placeholder" style="position: absolute; inset: 0; display: flex; align-items: center; justify-content: center; flex-direction: column; color: #ccc; text-align: center; padding: 20px;">
        <i class="fa-solid fa-video-slash" style="font-size: 2.5rem; margin-bottom: 12px;"></i>
        <p style="margin: 0;">Câmera indisponível no momento.</p>
        <p style="margin: 0; font-size: 0.9rem; opacity: 0.7;">Volte em breve para ver Poços de Caldas ao vivo.</p>
      </div>
    </div>
  </div>

  <div class="user-details" style="margin-top: 40px;">
    <a href="/" class="project-link">← Voltar para a página inicial</a>
  </div>
</section>

<script src="https://cdn.jsdelivr.net/npm/hls.js@1.5.15/dist/hls.min.js"></script>
<script>
  // Vídeo servido pelo Android (go2rtc) através do Cloudflare Tunnel.
  // Veja camera-kit/README.md para montar o retransmissor.
  const CAMERA_STREAM_URL = "https://camera.fabiohcnobre.dev.br/api/stream.m3u8?src=camera&mp4";
  const RETRY_MS = 15000;

  (function () {
    if (!CAMERA_STREAM_URL) return;

    const video = document.getElementById("camera-stream");
    const placeholder = document.getElementById("camera-placeholder");
    let hls = null;
    let retryTimer = null;

    function showStream() {
      placeholder.style.display = "none";
      video.style.display = "block";
      video.play().catch(function () {});
    }

    function showOffline() {
      video.style.display = "none";
      placeholder.style.display = "flex";
    }

    // A câmera pode estar fora do ar (Android reiniciando, sem internet…):
    // mostra o aviso e tenta de novo sozinha.
    function scheduleRetry() {
      showOffline();
      if (hls) { hls.destroy(); hls = null; }
      clearTimeout(retryTimer);
      retryTimer = setTimeout(start, RETRY_MS);
    }

    function start() {
      if (window.Hls && Hls.isSupported()) {
        hls = new Hls({ lowLatencyMode: true, liveDurationInfinity: true });
        hls.on(Hls.Events.MANIFEST_PARSED, showStream);
        hls.on(Hls.Events.ERROR, function (_e, data) {
          if (data.fatal) scheduleRetry();
        });
        hls.loadSource(CAMERA_STREAM_URL);
        hls.attachMedia(video);
      } else if (video.canPlayType("application/vnd.apple.mpegurl")) {
        video.src = CAMERA_STREAM_URL;
        video.load();
      }
    }

    // Safari/iPhone toca HLS nativo.
    video.addEventListener("loadedmetadata", function () { if (!hls) showStream(); });
    video.addEventListener("error", function () { if (!hls) scheduleRetry(); });

    start();
  })();
</script>
