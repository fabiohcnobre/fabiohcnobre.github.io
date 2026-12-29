---
layout: default_page
language: pt-br
permalink: /camera
title: Câmera Ao Vivo - Poços de Caldas
description: Acompanhe uma vista ao vivo de Poços de Caldas através da câmera.
image: https://fabiohcnobre.dev.br/assets/img/logo2.png
---

{% comment %}
  A câmera é transmitida para o YouTube Live pelo app Android "Fhcn.Cam"
  (projeto camera-android). O player mostra a live pública que estiver no ar
  no canal, então não precisa ser atualizado quando o YouTube cria uma live
  nova. A live precisa estar como "Pública" no YouTube Studio.
{% endcomment %}
{% assign youtube_channel = "UCEz1495FDAZiTm4wfUPT2nQ" %}

<section id="camera">
  <div class="user-details">
    <h1>Câmera Ao Vivo - Poços de Caldas</h1>
    <p>Uma vista ao vivo da cidade de Poços de Caldas, direto de uma câmera própria.</p>
  </div>

  <div class="user-details" style="margin-top: 20px;">
    <div id="camera-player-wrapper" style="max-width: 900px; margin: 0 auto; position: relative; background: #000; border-radius: 8px; overflow: hidden; aspect-ratio: 16 / 9;">
      <iframe
        src="https://www.youtube.com/embed/live_stream?channel={{ youtube_channel }}&autoplay=1&mute=1"
        title="Câmera ao vivo de Poços de Caldas"
        style="position: absolute; inset: 0; width: 100%; height: 100%; border: 0;"
        allow="autoplay; encrypted-media; picture-in-picture; fullscreen"
        allowfullscreen
        loading="lazy"
        referrerpolicy="strict-origin-when-cross-origin"></iframe>
    </div>
    <p style="margin-top: 12px; font-size: 0.9rem; opacity: 0.75;">
      Se aparecer "vídeo indisponível", a câmera está fora do ar no momento.
      <a href="https://www.youtube.com/channel/{{ youtube_channel }}/live" target="_blank" rel="noopener">Abrir no YouTube</a>
    </p>
  </div>

  <div class="user-details" style="margin-top: 40px;">
    <a href="/" class="project-link">← Voltar para a página inicial</a>
  </div>
</section>
