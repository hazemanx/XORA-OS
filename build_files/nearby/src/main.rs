//! Quick Share for XORA Nearby: Android phones, with no app on the phone.
//! A thin shell around rquickshare's engine (GPL-3.0,
//! github.com/Martichou/rquickshare) that talks in lines of JSON.
//!
//!   xora-quickshare NAME DOWNLOADS
//!
//! in:  {"cmd":"send","id","name","addr","files":[..]}
//!      {"cmd":"answer","id","action":"accept"|"reject"|"cancel"}
//! out: {"ev":"person",..}  {"ev":"transfer",..}
//! Ends when its input closes, so it never outlives Nearby.

use rqs_lib::channel::{ChannelAction, ChannelDirection, ChannelMessage};
use rqs_lib::{OutboundPayload, SendInfo, Visibility, RQS};
use serde_json::{json, Value};
use std::io::Write;
use tokio::io::{AsyncBufReadExt, BufReader};
use tokio::sync::broadcast::{self, error::RecvError};

fn say(ev: &str, mut v: Value) {
    v["ev"] = json!(ev);
    let mut o = std::io::stdout().lock();
    if writeln!(o, "{v}").and_then(|_| o.flush()).is_err() {
        std::process::exit(0);
    }
}

fn text(v: &Value, k: &str) -> String {
    v[k].as_str().unwrap_or_default().to_owned()
}

#[tokio::main(flavor = "multi_thread", worker_threads = 2)]
async fn main() {
    let mut args = std::env::args().skip(1);
    let name = args.next().unwrap_or_else(|| "XORA".into());
    let folder = args.next().map(Into::into);
    std::env::set_var("XORA_QUICKSHARE_NAME", &name);
    let port = std::env::var("XORA_QUICKSHARE_PORT").ok().and_then(|p| p.parse().ok());

    let mut rqs = RQS::new(Visibility::Visible, port, folder);
    let (send, _near) = match rqs.run().await {
        Ok(r) => r,
        Err(e) => {
            eprintln!("quick share: {e}");
            std::process::exit(1);
        }
    };
    let (found, mut people) = broadcast::channel(64);
    if let Err(e) = rqs.discovery(found) {
        eprintln!("quick share: {e}");
    }
    let mut news = rqs.message_sender.subscribe();
    tokio::spawn(async move {
        loop {
            match people.recv().await {
                Ok(p) => say("person", serde_json::to_value(p).unwrap_or_default()),
                Err(RecvError::Lagged(_)) => {}
                Err(RecvError::Closed) => break,
            }
        }
    });
    tokio::spawn(async move {
        loop {
            match news.recv().await {
                Ok(m) if m.direction == ChannelDirection::LibToFront => {
                    say("transfer", serde_json::to_value(m).unwrap_or_default())
                }
                Ok(_) | Err(RecvError::Lagged(_)) => {}
                Err(RecvError::Closed) => break,
            }
        }
    });

    let mut lines = BufReader::new(tokio::io::stdin()).lines();
    while let Ok(Some(line)) = lines.next_line().await {
        let Ok(v) = serde_json::from_str::<Value>(&line) else { continue };
        match v["cmd"].as_str() {
            Some("send") => {
                let files = v["files"].as_array().map(|a| a.iter().filter_map(|f| f.as_str().map(str::to_owned)).collect()).unwrap_or_default();
                let _ = send.send(SendInfo { id: text(&v, "id"), name: text(&v, "name"), addr: text(&v, "addr"), ob: OutboundPayload::Files(files) }).await;
            }
            Some("answer") => {
                let action = match v["action"].as_str() {
                    Some("accept") => ChannelAction::AcceptTransfer,
                    Some("cancel") => ChannelAction::CancelTransfer,
                    _ => ChannelAction::RejectTransfer,
                };
                let _ = rqs.message_sender.send(ChannelMessage { id: text(&v, "id"), direction: ChannelDirection::FrontToLib, action: Some(action), ..Default::default() });
            }
            _ => {}
        }
    }
    std::process::exit(0);
}
