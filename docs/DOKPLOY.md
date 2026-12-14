# Deploy no Dokploy (Navidrome)

Guia para subir o Navidrome no Dokploy via `Dockerfile` da raiz (igual ao Polaris), reaproveitando o mesmo storage SeaweedFS (`/srv/mymusic/music`) ou subindo toda a stack do zero.

## 1. Criar a aplicação (Dockerfile da raiz)

1. No projeto do Dokploy: **Create Service → Application**.
2. **Provider:** GitHub/Git apontando para este repositório, branch `master`.
3. **Build Type:** `Dockerfile`

| Campo               | Valor        |
|---------------------|--------------|
| Docker File         | `Dockerfile` |
| Docker Context Path | `.`          |
| Docker Build Stage  | `final`      |

### Volumes (Advanced → Volumes / Mounts)

| Tipo         | Origem (host)        | Destino no container | Obs.                             |
|--------------|----------------------|----------------------|----------------------------------|
| Volume Mount | `navidrome-data`     | `/data`              | banco SQLite, config e cache     |
| Bind Mount   | `/srv/mymusic/music` | `/music`             | coleção de músicas, marcar `:ro` |

`/data` precisa persistir: sem ele cada deploy perde usuários, playlists e índice.

### Swarm Settings → Update Config

Configure `Order` = `stop-first`. O banco SQLite em `/data` aceita um processo por vez; com `start-first` o container novo pode falhar com erro de lock no banco durante a troca.

## 2. Domínio (Domains)

| Campo          | Valor                      |
|----------------|----------------------------|
| Host           | `navidrome.seudominio.com` |
| Container Port | `4533`                     |
| HTTPS          | ligado (Let's Encrypt)     |

*(Opcional)* Se subir também o **Feishin** (UI web estilo Spotify via Compose), adicione um segundo domínio apontando para a porta `9180` do serviço `feishin`.

## 3. Variáveis de ambiente

Recomendadas:
- `TZ=America/Sao_Paulo`
- `ND_DEFAULTTHEME=Spotify-ish`
- `ND_SCANSCHEDULE=@every 30m`
- `ND_ENABLETRANSCODINGCONFIG=true`

Opcionais:
- `ND_BASEURL`: preencha apenas se servir em subpath (ex.: `/navidrome`).
- `ND_SPOTIFY_ID` / `ND_SPOTIFY_SECRET` ou `ND_LASTFM_APIKEY` / `ND_LASTFM_SECRET`: fotos e biografias de artistas.

Healthcheck: `GET /ping` na porta `4533`.

## Alternativa rápida: Compose com imagem oficial

Se não precisar compilar a partir do código-fonte na VPS (evita build de Go + Node + C), use **Create Service → Compose** apontando para [`deploy/navidrome.dokploy.compose.yml`](../deploy/navidrome.dokploy.compose.yml) (já inclui `deluan/navidrome:latest`, `healthcheck` e o bloco opcional do **Feishin** na porta `9180`).

## Teste local

Use `deploy/navidrome.local.compose.yml` (veja [`deploy/README.md`](../deploy/README.md)):

```powershell
docker compose --env-file deploy\.env -f deploy\navidrome.local.compose.yml --profile feishin up -d
```

## Músicas no SeaweedFS (S3)

O Navidrome não recebe upload de música: só lê `/music`. Os arquivos ficam num bucket S3 do SeaweedFS, montado no host via FUSE:

```
upload S3 ──► SeaweedFS (bucket music) ──► weed mount ──► /srv/mymusic/music (host) ──► /music (Navidrome)
```

- **Se o SeaweedFS já está rodando para o Polaris:** você não precisa criar outro. O `/srv/mymusic/music` já está montado no host com `uid=1000`, `gid=1000` e `allowOthers`, pronto para o Navidrome ler em paralelo em `:ro`.
- **Se for subir do zero:** no projeto do Dokploy, crie um serviço **Compose** `SeaweedFS` usando [`deploy/seaweedfs.compose.yml`](../deploy/seaweedfs.compose.yml):
  - `seaweedfs`: master + volume + filer na rede interna `storage`.
  - `s3`: gateway S3 autenticado (domínio → porta `8333`).
  - `mount`: `weed mount` do bucket `music` em `/srv/mymusic/music` (`rshared`, `privileged`, `/dev/fuse`).
  - Environment do compose: `S3_ACCESS_KEY` e `S3_SECRET_KEY`.

### Enviar músicas

Use o **MyMusicManager**: ele envia, organiza e apaga álbuns diretamente no bucket S3 `music` do SeaweedFS (o mesmo montado em `/srv/mymusic/music`), e possui o botão **Scan Navidrome** para disparar `/rest/startScan` após o envio (além do scan periódico configurado via `ND_SCANSCHEDULE`). *(Obs.: o Feishin é apenas player web/desktop e não faz upload de músicas.)*

## Cuidados

- Não ponha domínio no serviço `seaweedfs`: o Dokploy o ligaria à `dokploy-network` e qualquer app do servidor leria o filer sem senha.
- Se o serviço `SeaweedFS` reiniciar, o mount FUSE é refeito; reinicie o serviço do Navidrome em seguida para ele enxergar o mount novo.
- Em updates do container Navidrome, mantenha `Order = stop-first` para evitar contenção no SQLite.
- `/music` é somente leitura: apagar ou renomear arquivos deve ser feito no bucket S3 (pelo `MyMusicManager` ou cliente S3).
