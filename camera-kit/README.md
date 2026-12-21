# Câmera ao vivo em fabiohcnobre.dev.br/camera

```
Câmera (RTSP, 192.168.1.131)
   │  rede local
   ▼
Android sempre ligado ── Termux: go2rtc (RTSP → HLS) + cloudflared
   │  Cloudflare Tunnel (sem abrir porta no roteador)
   ▼
https://camera.fabiohcnobre.dev.br  ──►  página https://fabiohcnobre.dev.br/camera
```

- A senha da câmera e o token do túnel ficam **só no Android** (`~/camera/camera.env`). Nada disso vai para este repositório, que é público.
- O go2rtc só responde às 5 rotas de vídeo HLS (`allow_paths`). O painel e a API de administração ficam desligados, porque eles permitiriam rodar comandos no celular.
- O vídeo é **público**: qualquer pessoa que abrir a página vê a câmera.

---

## 1. Passar o DNS do domínio para a Cloudflare (uma vez só)

O Cloudflare Tunnel só cria `camera.fabiohcnobre.dev.br` se o domínio usar o DNS da Cloudflare. Hoje o DNS está no Registro.br. O plano gratuito basta.

1. Crie uma conta em <https://dash.cloudflare.com> → **Add a domain** → `fabiohcnobre.dev.br` → plano **Free**.
2. A Cloudflare importa os registros sozinha. **Confira se estes estão lá** (eram os que existiam em 21/12/2026) e crie os que faltarem:

   | Tipo  | Nome              | Conteúdo                                                     | Proxy        |
   |-------|-------------------|--------------------------------------------------------------|--------------|
   | A     | `@`               | `185.199.108.153`                                            | DNS only (cinza) |
   | A     | `@`               | `185.199.109.153`                                            | DNS only     |
   | A     | `@`               | `185.199.110.153`                                            | DNS only     |
   | A     | `@`               | `185.199.111.153`                                            | DNS only     |
   | A ou CNAME | `www`        | `185.199.108.153` (ou CNAME `fabiohcnobre.github.io`)        | DNS only     |
   | MX    | `@`               | `mx01.mail.icloud.com` (prioridade 10)                       | —            |
   | MX    | `@`               | `mx02.mail.icloud.com` (prioridade 10)                       | —            |
   | CNAME | `sig1._domainkey` | `sig1.dkim.fabiohcnobre.dev.br.at.icloudmailadmin.com`       | DNS only     |
   | TXT   | `@`               | `google-site-verification=d6z5Hk4kplVcWas26WYp4hBYl41gpO17TH1llUm3MtM` | — |

   Os registros do GitHub Pages ficam **DNS only** (nuvem cinza) para o GitHub continuar emitindo o HTTPS do site. Os registros do iCloud mantêm seu e-mail funcionando.
3. Anote os dois nameservers que a Cloudflare mostrar (algo como `xxx.ns.cloudflare.com`).
4. No <https://registro.br> → seu domínio → **DNS → Alterar servidores DNS** → coloque os dois da Cloudflare.
   - ⚠️ Se aparecer **DNSSEC** ativo, desative ou remova os registros DS ao trocar os servidores. Se o DS antigo ficar, o domínio sai do ar.
5. Espere a Cloudflare mostrar o domínio como **Active**. Leva de minutos a algumas horas. Depois teste se `https://fabiohcnobre.dev.br` continua abrindo.

## 2. Criar o túnel na Cloudflare

1. No painel: **Zero Trust → Networks → Tunnels → Create a tunnel → Cloudflared**. Dê o nome `camera`.
2. Na tela de instalação, copie o **token**: o texto longo depois de `--token` em qualquer um dos comandos mostrados. Guarde para o passo 3.
3. Em **Public hostnames → Add a public hostname**:
   - Subdomain: `camera`
   - Domain: `fabiohcnobre.dev.br`
   - Service: **HTTP** → `localhost:1984`
4. Salve.

## 3. Preparar o Android

1. Instale pelo **F-Droid** (<https://f-droid.org>): **Termux** e **Termux:Boot**. A versão do Termux na Play Store é antiga e não funciona. Os dois apps precisam vir da mesma loja.
2. Abra o **Termux:Boot** uma vez, para o Android liberar a inicialização automática.
3. Em **Configurações → Bateria**, coloque **Termux** e **Termux:Boot** como **Sem restrições** / **Não otimizar**.
4. Deixe o Android no carregador, no mesmo Wi-Fi da câmera.
5. No roteador, reserve o IP `192.168.1.131` para a câmera (reserva DHCP). Assim o IP dela não muda.

## 4. Instalar o retransmissor (no Termux)

Com este repositório publicado, o script fica em `https://fabiohcnobre.dev.br/camera-kit/camera.sh`:

```bash
curl -fLo camera.sh https://fabiohcnobre.dev.br/camera-kit/camera.sh
bash camera.sh setup
```

O script instala tudo e pergunta:

- IP, porta, usuário e **senha** da câmera. A senha não aparece enquanto você digita.
- Caminho: `onvif1` para alta resolução ou `onvif2` para baixa. No Android, `onvif2` é mais leve.
- Transporte: comece com `tcp`.
- O **token** do túnel, do passo 2.

No fim ele testa o vídeo. Se aparecer `vídeo local (HLS): FALHOU`, troque para UDP. Muitas câmeras que usam `/onvif1` só mandam vídeo por UDP:

```bash
bash ~/camera/camera.sh transport udp
```

Depois abra <https://fabiohcnobre.dev.br/camera>.

## Comandos do dia a dia

```bash
bash ~/camera/camera.sh status          # está rodando? o vídeo funciona?
bash ~/camera/camera.sh logs            # últimas linhas dos logs
bash ~/camera/camera.sh restart
bash ~/camera/camera.sh stop
bash ~/camera/camera.sh setup           # trocar senha, token ou caminho
```

Se o Android reiniciar, o Termux:Boot liga tudo de novo sozinho em cerca de 20 segundos.

## Problemas comuns

| Sintoma | O que fazer |
|---|---|
| `vídeo local: FALHOU` | `transport udp`. Se não resolver, confira IP e senha abrindo a câmera no VLC. |
| `tunnel: rodando`, mas a página fica em "Câmera indisponível" | Veja `logs` (linhas do cloudflared). Confira se o hostname público aponta para `HTTP localhost:1984`. |
| Funciona no iPhone e não no Chrome, ou o contrário | A câmera pode estar mandando **H.265**. No app da câmera, mude o codec de vídeo para **H.264**. |
| Para depois de um tempo com a tela apagada | Revise a etapa da bateria (3.3). Alguns Androids (Xiaomi, Samsung) também pedem "Início automático" ligado para o Termux. |
| Quero ver a câmera só eu, com login | Zero Trust → Access → Applications → proteja `camera.fabiohcnobre.dev.br` com seu e-mail. Aí a página pública deixa de mostrar o vídeo. |
