//! `hyperbox-jmap` against a real JMAP server: Stalwart from `tools/jmap_server.py up`, which
//! prints the environment these tests read. Without `HYPERBOX_JMAP_SERVER` they do nothing, so a
//! plain `cargo test` never needs Docker.
//!
//! The fixture mail is the tool's `MAIL`: five messages to Ada, four in the Inbox and one in
//! Travel, the two newest unread.

use std::collections::BTreeMap;
use std::sync::Arc;

use hyperbox_core::contract::model::{FlagChanges, FolderRole};
use hyperbox_core::contract::source::{
    Action, Applied, Change, MailSource, PasswordSource, RemoteSummary, SyncCursor,
};
use hyperbox_core::contract::{BoxFuture, Error, Result};
use hyperbox_jmap::{Jmap, SignIn};
use serde_json::{Value, json};

/// The server's address, the session URL, the user and the password; `None` without a server.
struct Server {
    origin: String,
    session: String,
    user: String,
    password: String,
}

impl Server {
    fn from_env() -> Option<Self> {
        let var = |key: &str| std::env::var(key).ok();
        let Some(origin) = var("HYPERBOX_JMAP_SERVER") else {
            eprintln!("no HYPERBOX_JMAP_SERVER: run `tools/jmap_server.py up` first; skipped");
            return None;
        };
        Some(Self {
            origin,
            session: var("HYPERBOX_JMAP_SESSION")?,
            user: var("HYPERBOX_JMAP_USER")?,
            password: var("HYPERBOX_JMAP_PASSWORD")?,
        })
    }

    fn client(&self, password: &str) -> Jmap {
        let sign_in = SignIn::Password {
            user: self.user.clone(),
            password: Arc::new(Secret(password.to_owned())),
        };
        Jmap::routed(sign_in, &self.session, &[], &self.origin).unwrap()
    }

    /// One method call as the user, outside the crate: the change a test makes on the server.
    async fn call(&self, name: &str, args: Value) -> Value {
        let body = json!({
            "using": ["urn:ietf:params:jmap:core", "urn:ietf:params:jmap:mail"],
            "methodCalls": [[name, args, "0"]],
        });
        let answer: Value = reqwest::Client::new()
            .post(format!("{}/jmap/", self.origin))
            .basic_auth(&self.user, Some(&self.password))
            .json(&body)
            .send()
            .await
            .unwrap()
            .json()
            .await
            .unwrap();
        answer["methodResponses"][0][1].clone()
    }
}

struct Secret(String);

impl PasswordSource for Secret {
    fn password(&self) -> BoxFuture<'_, Result<String>> {
        Box::pin(async move { Ok(self.0.clone()) })
    }
}

fn subject(summary: &RemoteSummary) -> String {
    String::from_utf8_lossy(&summary.headers)
        .lines()
        .find_map(|l| l.strip_prefix("Subject: "))
        .unwrap_or_default()
        .to_owned()
}

/// The first sync to its end: every Summary by subject, and the cursor after it.
async fn first_sync(jmap: &Jmap) -> (BTreeMap<String, RemoteSummary>, SyncCursor) {
    let mut all = BTreeMap::new();
    let mut cursor = None;
    loop {
        let page = jmap.sync(cursor.as_ref(), 2).await.unwrap();
        for change in page.changes {
            if let Change::Summary(s) = change {
                all.insert(subject(&s), s);
            }
        }
        if !page.more {
            return (all, page.cursor);
        }
        cursor = Some(page.cursor);
    }
}

#[tokio::test]
async fn stalwart_signs_in_with_a_password_and_lists_the_folders() {
    let Some(server) = Server::from_env() else {
        return;
    };
    let jmap = server.client(&server.password);
    let session = jmap.connect().await.unwrap();
    assert!(session.submission);
    let folders = jmap.folders().await.unwrap();
    let roles: Vec<_> = folders.iter().filter_map(|f| f.role).collect();
    for role in [
        FolderRole::Inbox,
        FolderRole::Sent,
        FolderRole::Drafts,
        FolderRole::Trash,
        FolderRole::Spam,
    ] {
        assert!(roles.contains(&role), "{role:?} in {folders:?}");
    }
    assert!(
        folders
            .iter()
            .any(|f| f.name == "Travel" && f.role.is_none())
    );
}

#[tokio::test]
async fn stalwart_refuses_a_wrong_password_as_auth() {
    let Some(server) = Server::from_env() else {
        return;
    };
    let jmap = server.client("not-the-password");
    assert!(matches!(jmap.connect().await, Err(Error::Auth(_))));
}

#[tokio::test]
async fn stalwart_first_sync_brings_the_fixture_mail_and_its_bodies() {
    let Some(server) = Server::from_env() else {
        return;
    };
    let jmap = server.client(&server.password);
    let folders = jmap.folders().await.unwrap();
    let travel = &folders
        .iter()
        .find(|f| f.name == "Travel")
        .unwrap()
        .remote_id;
    let (mail, _) = first_sync(&jmap).await;
    assert_eq!(mail.len(), 5, "{:?}", mail.keys());
    assert_eq!(mail["Your flight is confirmed"].folders, [travel.clone()]);
    assert!(!mail["Lunch on Friday"].flags.seen);
    assert!(mail["Welcome to the team"].flags.seen);
    let body = jmap.body(&mail["Lunch on Friday"].remote_id).await.unwrap();
    assert!(String::from_utf8_lossy(&body).contains("A test message for Hyperbox"));
}

#[tokio::test]
async fn stalwart_changes_bring_a_flag_set_on_the_server() {
    let Some(server) = Server::from_env() else {
        return;
    };
    let jmap = server.client(&server.password);
    let session = jmap.connect().await.unwrap();
    let (mail, cursor) = first_sync(&jmap).await;
    let id = mail["The quarterly report"].remote_id.clone();
    // Flip the flag, whatever an earlier run left.
    let got = server
        .call(
            "Email/get",
            json!({ "accountId": session.account, "ids": [id], "properties": ["keywords"] }),
        )
        .await;
    let flagged = got["list"][0]["keywords"]["$flagged"] != true;
    let set = server
        .call(
            "Email/set",
            json!({
                "accountId": session.account,
                "update": { &id: { "keywords/$flagged": if flagged { json!(true) } else { Value::Null } } },
            }),
        )
        .await;
    assert!(set["updated"].get(&id).is_some(), "{set}");

    let page = jmap.sync(Some(&cursor), 50).await.unwrap();
    let flags = page.changes.iter().find_map(|c| match c {
        Change::Flags { remote_id, flags } if *remote_id == id => Some(*flags),
        Change::Summary(s) if s.remote_id == id => Some(s.flags),
        _ => None,
    });
    assert_eq!(
        flags.map(|f| f.starred),
        Some(flagged),
        "{:?}",
        page.changes
    );
}

#[tokio::test]
async fn stalwart_takes_flags_moves_and_trash() {
    let Some(server) = Server::from_env() else {
        return;
    };
    let jmap = server.client(&server.password);
    let session = jmap.connect().await.unwrap();
    let folders = jmap.folders().await.unwrap();
    let id_of = |role: Option<FolderRole>, name: &str| {
        folders
            .iter()
            .find(|f| f.role == role && (role.is_some() || f.name == name))
            .unwrap()
            .remote_id
            .clone()
    };
    let (inbox, trash) = (
        id_of(Some(FolderRole::Inbox), ""),
        id_of(Some(FolderRole::Trash), ""),
    );
    let travel = id_of(None, "Travel");
    let (mail, _) = first_sync(&jmap).await;
    let id = mail["Photos from the trip"].remote_id.clone();
    let stored = |property: &'static str| {
        let (server, account, id) = (&server, &session.account, &id);
        async move {
            let args = json!({ "accountId": account, "ids": [id], "properties": [property] });
            server.call("Email/get", args).await["list"][0][property].clone()
        }
    };
    let apply = |action: Action| {
        let jmap = &jmap;
        async move { assert_eq!(jmap.apply(&action).await.unwrap(), Applied::Unchanged) }
    };
    let moved = |add: &str, remove: &str| Action::Move {
        remote_id: id.clone(),
        add: vec![add.to_owned()],
        remove: vec![remove.to_owned()],
    };
    let flags = |starred| Action::SetFlags {
        remote_id: id.clone(),
        changes: FlagChanges {
            seen: None,
            starred: Some(starred),
            answered: None,
        },
    };

    apply(flags(true)).await;
    assert_eq!(stored("keywords").await["$flagged"], true);
    apply(flags(false)).await;
    assert!(stored("keywords").await.get("$flagged").is_none());

    apply(moved(&travel, &inbox)).await;
    assert_eq!(stored("mailboxIds").await, json!({ &travel: true }));
    apply(Action::Trash {
        remote_id: id.clone(),
    })
    .await;
    assert_eq!(stored("mailboxIds").await, json!({ &trash: true }));
    // Back where the fixture had it.
    apply(moved(&inbox, &trash)).await;
    assert_eq!(stored("mailboxIds").await, json!({ &inbox: true }));
}
