# potel demo

Processes made-up orders and shows their traces, metrics and events in Grafana. You need Docker and PowerShell 7.7.

```powershell
Install-PSResource potel

cd samples/demo
docker compose up -d --wait
./demo.ps1               # runs for two minutes, then prints links to Grafana
docker compose down      # removes everything, including the data
```

To use a local build of potel, run `./demo.ps1 -Potel ../../publish/potel/potel.psd1`.

## The dashboard

Metrics come from Prometheus, events from Loki and the list of declined orders from Tempo.

![Grafana dashboard with the number of completed and declined orders, orders per minute, order duration, recent events and declined orders](../../docs/images/grafana-dashboard.png)

## A completed order

[Orders.psm1](Orders.psm1) never starts an activity itself. Each function has the `[Potel.TraceActivity()]` attribute, and functions that it calls become child spans. The `GET` span comes from `Add-HttpClientInstrumentation`.

![Trace of a completed order with spans for checking stock, taking payment, the web request and sending the confirmation](../../docs/images/grafana-trace.png)

## A declined order

When a function throws, its span is marked as failed and the error is recorded. The error goes on to the caller as usual, so `Submit-Order` is marked as well.

![Trace of a declined order in which the payment and the order are marked as failed](../../docs/images/grafana-trace-error.png)

## What is in this folder

| File | Purpose |
|---|---|
| [demo.ps1](demo.ps1) | Sends each signal to its own store and submits the orders |
| [Orders.psm1](Orders.psm1) | The traced module, which the integration tests also use |
| [docker-compose.yaml](docker-compose.yaml) | Grafana, Tempo, Prometheus and Loki, on local ports from 13000 up |

Grafana runs without a login and is only reachable from your own computer. Don't use this setup for anything but the demo.
