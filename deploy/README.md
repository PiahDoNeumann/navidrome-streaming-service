# Deploy e Teste do Navidrome

Arquivos de apoio para testar o Navidrome localmente no Docker e subir no Dokploy em paralelo ao Polaris, reaproveitando o mesmo storage SeaweedFS (`/srv/mymusic/music`).

---

## 1. Teste local no Docker

1. Copie `deploy/.env.example` para `deploy/.env` (ou defina `LOCAL_MUSIC_DIR` no ambiente) apontando para uma pasta local com algumas músicas para teste:
   ```powershell
   Copy-Item deploy\.env.example deploy\.env
   ```
   Ajuste `LOCAL_MUSIC_DIR` em `deploy/.env` (ex.: `D:\Musicas`).

2. Suba apenas o Navidrome:
   ```powershell
   docker compose --env-file deploy\.env -f deploy\navidrome.local.compose.yml up -d
   ```
   Acesse `http://localhost:4533` (o tema padrão já vem como `Spotify-ish`).

3. **(Opcional) Subir com Feishin (UI estilo Spotify):**
   ```powershell
   docker compose --env-file deploy\.env -f deploy\navidrome.local.compose.yml --profile feishin up -d
   ```
   Acesse o Feishin em `http://localhost:9180`.

4. Para derrubar o ambiente local:
   ```powershell
   docker compose -f deploy\navidrome.local.compose.yml --profile feishin down
   ```

---

## 2. Subir no Dokploy (em paralelo ao Polaris)

Guia completo em [docs/DOKPLOY.md](../docs/DOKPLOY.md) (inclui Compose oficial, Application via `Dockerfile`, `stop-first` para SQLite e stack do SeaweedFS em [deploy/seaweedfs.compose.yml](seaweedfs.compose.yml)).

Como o SeaweedFS já monta o bucket em `/srv/mymusic/music` no host (com `uid=1000`, `gid=1000`, `allowOthers`), o Navidrome pode ler a mesma pasta em modo somente leitura (`:ro`) sem derrubar o Polaris.

1. No Dokploy, crie um novo serviço **Compose** apontando para este repositório e selecione `deploy/navidrome.dokploy.compose.yml`.
2. Configure o domínio do serviço `navidrome` apontando para a porta `4533`.
3. (Opcional) Para usar o **Feishin** no Dokploy, descomente o bloco `feishin` no `deploy/navidrome.dokploy.compose.yml`, defina `NAVIDROME_PUBLIC_URL` nas variáveis de ambiente do Dokploy e associe um segundo domínio à porta `9180`.
4. (Opcional) Para buscar fotos/bios de artistas automaticamente, configure `ND_SPOTIFY_ID` / `ND_SPOTIFY_SECRET` ou `ND_LASTFM_APIKEY` / `ND_LASTFM_SECRET` no Dokploy.

---

## 3. Envio de álbuns

O envio de álbuns para o bucket S3 do SeaweedFS e o disparo do scan no Navidrome (`/rest/startScan`) são feitos diretamente pelo **MyMusicManager**. *(O script antigo foi arquivado em `deploy/archived/enviar.ps1`.)*
