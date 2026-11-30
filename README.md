<p align="center"><img src="docs/banner.svg" alt="sharp-search"></p>

MCP server for web search and page fetching, passing bot challenges, without a browser. No configuration, no
API keys.

A nice improvement for example is full access to reddit posts and comments.

![The agent calls server.py over MCP. search goes through SearXNG to search engines; fetch goes through fetch.py to websites, with bot checks solved in a Deno sandbox.](docs/how-it-works.svg)

## Comparison

<picture>
  <source media="(max-width: 767px)" srcset="docs/bench-stacked.svg">
  <img src="docs/bench.svg" width="100%" alt="Bot-protected pages fetched, out of 64: Exa 69%, sharp-search 66%, Scrapling stealth 48%, mcp-searxng 38%, Scrapling HTTP 33%, wigolo 31%, DuckDuckGo MCP 23%, Fetch MCP 16%, open-webSearch 13%, Claude Code 13%, Playwright MCP 9%. Peak memory: Fetch MCP 94 MB, DuckDuckGo MCP 94 MB, open-webSearch 176 MB, sharp-search 235 MB, Scrapling HTTP 240 MB, Playwright MCP 773 MB, Scrapling stealth 1,226 MB, mcp-searxng 1,243 MB, wigolo 2,682 MB. Tool definition size in characters: sharp-search 974, Fetch MCP 1,161, Claude Code 2,024, Exa 2,430, open-webSearch 2,792, DuckDuckGo MCP 3,161, mcp-searxng 7,602, Playwright MCP 22,260, wigolo 36,043, Scrapling 49,861.">
</picture>

## Setup

Pull the image first (so the client doesn't time out on the first start while it downloads):

```sh
docker pull ghcr.io/belluxx/sharp-search-mcp
```

For Cursor and VS Code, in one click:

[![Install in Cursor](https://cursor.com/deeplink/mcp-install-dark.svg)](https://cursor.com/install-mcp?name=sharp-search&config=eyJjb21tYW5kIjoiZG9ja2VyIiwiYXJncyI6WyJydW4iLCItaSIsIi0tcm0iLCItLXB1bGw9YWx3YXlzIiwiZ2hjci5pby9iZWxsdXh4L3NoYXJwLXNlYXJjaC1tY3AiXX0=)
[![Install in VS Code](https://img.shields.io/badge/VS_Code-Install_Server-0098FF?style=flat-square&logo=visualstudiocode&logoColor=white)](https://insiders.vscode.dev/redirect/mcp/install?name=sharp-search&config=%7B%22command%22%3A%22docker%22%2C%22args%22%3A%5B%22run%22%2C%22-i%22%2C%22--rm%22%2C%22--pull%3Dalways%22%2C%22ghcr.io%2Fbelluxx%2Fsharp-search-mcp%22%5D%7D)

Claude Code:

```sh
claude mcp add -s user sharp-search -- docker run -i --rm --pull=always ghcr.io/belluxx/sharp-search-mcp
```

Codex:

```sh
codex mcp add sharp-search -- docker run -i --rm --pull=always ghcr.io/belluxx/sharp-search-mcp
```

Pi:

```sh
pi mcp add sharp-search --exposure direct -- docker run -i --rm --pull=always ghcr.io/belluxx/sharp-search-mcp
```

## Blocked pages

A fetch sends requests as Safari. If a site blocks it, it is fetched again as the link previews
of Slack and iMessage. To skip those retries, add `--no-fallbacks`:

```sh
docker run -i --rm --pull=always ghcr.io/belluxx/sharp-search-mcp --no-fallbacks
```

## Security stuff

- fetch only connects to public IPs, including after redirects, so it can't reach localhost or your
  LAN.
- Bot-check scripts run in [happy-dom](https://github.com/capricorn86/happy-dom), inside a Deno
  sandbox with no file, process or network access + a time and memory limit.

For extra hardening:

```sh
docker run -i --rm --pull=always --read-only --tmpfs /tmp --cap-drop ALL --security-opt no-new-privileges --memory 512m ghcr.io/belluxx/sharp-search-mcp
```
