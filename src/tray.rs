use crate::client::translate;
#[cfg(windows)]
use crate::ipc::Data;
use base::config::keys;
#[cfg(windows)]
use hbb_common::{config::LocalConfig, tokio};
use hbb_common::{allow_err, log};
#[cfg(windows)]
use std::time::{Duration, Instant};

#[cfg(windows)]
const HIDE_TRAY_WHEN_IDLE: &str = "allow-hide-tray-when-idle";
#[cfg(windows)]
const TRAY_STATUS_MAX_AGE: Duration = Duration::from_millis(750);

#[cfg(windows)]
#[derive(Clone, Copy)]
struct TrayStatus {
    count: usize,
    can_hide: bool,
    observed_at: Instant,
}

#[cfg(windows)]
impl TrayStatus {
    fn is_fresh(self, now: Instant) -> bool {
        now.duration_since(self.observed_at) < TRAY_STATUS_MAX_AGE
    }
}

#[cfg(windows)]
fn should_show_tray(status: Option<TrayStatus>, now: Instant) -> bool {
    !status.is_some_and(|status| status.count == 0 && status.can_hide && status.is_fresh(now))
}

pub fn start_tray() {
    if crate::ui_interface::get_builtin_option(keys::OPTION_HIDE_TRAY) == "Y" {
        #[cfg(not(target_os = "macos"))]
        {
            return;
        }
    }

    #[cfg(target_os = "linux")]
    crate::server::check_zombie();

    allow_err!(make_tray());
}

fn make_tray() -> hbb_common::ResultType<()> {
    // https://github.com/tauri-apps/tray-icon/blob/dev/examples/tao.rs
    use hbb_common::anyhow::Context;
    use tao::event_loop::{ControlFlow, EventLoopBuilder};
    use tray_icon::{
        menu::{Menu, MenuEvent, MenuItem},
        TrayIcon, TrayIconBuilder, TrayIconEvent as TrayEvent,
    };

    // Duplicated tray icons kept piling up through the blind spots of
    // `check_process("--tray", ..)`. https://github.com/rustdesk/rustdesk/issues/15689
    #[cfg(windows)]
    if !crate::platform::windows::try_lock_tray_single_instance() {
        log::info!("Another tray process is already running in this session, exit");
        return Ok(());
    }

    let icon;
    #[cfg(target_os = "macos")]
    {
        icon = include_bytes!("../res/mac-tray-dark-x2.png"); // use as template, so color is not important
    }
    #[cfg(not(target_os = "macos"))]
    {
        icon = include_bytes!("../res/tray-icon.ico");
    }

    let (icon_rgba, icon_width, icon_height) = {
        let image = load_icon_from_asset()
            .unwrap_or(image::load_from_memory(icon).context("Failed to open icon path")?)
            .into_rgba8();
        let (width, height) = image.dimensions();
        let rgba = image.into_raw();
        (rgba, width, height)
    };
    let icon = tray_icon::Icon::from_rgba(icon_rgba, icon_width, icon_height)
        .context("Failed to open icon")?;

    let mut event_loop = EventLoopBuilder::new().build();

    let tray_menu = Menu::new();
    let hide_stop_service = crate::ui_interface::get_builtin_option(
        keys::OPTION_HIDE_STOP_SERVICE,
    ) == "Y";
    // The tray icon is only shown when the service is running, so we don't need to check
    // the `stop-service` option here.
    let quit_i = if !hide_stop_service {
        Some(MenuItem::new(translate("Stop service".to_owned()), true, None))
    } else {
        None
    };
    let open_i = MenuItem::new(translate("Open".to_owned()), true, None);
    if let Some(quit_i) = &quit_i {
        tray_menu.append_items(&[&open_i, quit_i]).ok();
    } else {
        tray_menu.append_items(&[&open_i]).ok();
    }
    let tooltip = |count: usize| {
        if count == 0 {
            format!(
                "{} {}",
                crate::get_app_name(),
                translate("Service is running".to_owned()),
            )
        } else {
            format!(
                "{} - {}\n{}",
                crate::get_app_name(),
                translate("Ready".to_owned()),
                translate("{".to_string() + &format!("{count}") + "} sessions"),
            )
        }
    };
    let create_tray = move |count| {
        let mut builder = TrayIconBuilder::new()
            .with_id(crate::get_app_name().to_lowercase())
            .with_menu(Box::new(tray_menu.clone()))
            .with_tooltip(tooltip(count))
            .with_icon(icon.clone());
        #[cfg(target_os = "macos")]
        {
            builder = builder.with_icon_as_template(true);
        }
        #[cfg(target_os = "windows")]
        {
            // Required since tray-icon 0.17 (fixes #15215, #15222, #15410).
            builder = builder.with_menu_on_left_click(false);
        }
        match builder.build() {
            Ok(tray) => Some(tray),
            Err(err) => {
                log::error!("Failed to create tray icon: {}", err);
                None
            }
        }
    };
    let mut _tray_icon: Option<TrayIcon> = None;

    let menu_channel = MenuEvent::receiver();
    let tray_channel = TrayEvent::receiver();
    #[cfg(windows)]
    let (ipc_sender, ipc_receiver) = std::sync::mpsc::channel::<Option<TrayStatus>>();
    #[cfg(windows)]
    let mut latest_status = None;
    #[cfg(windows)]
    let mut last_tooltip_count = 0;
    #[cfg(windows)]
    let mut next_tray_creation = Instant::now();

    let open_func = move || {
        if cfg!(not(feature = "flutter")) {
            crate::run_me::<&str>(vec![]).ok();
            return;
        }
        #[cfg(target_os = "macos")]
        crate::platform::macos::handle_application_should_open_untitled_file();
        #[cfg(target_os = "windows")]
        {
            // Do not use "start uni link" way, it may not work on some Windows, and pop out error
            // dialog, I found on one user's desktop, but no idea why, Windows is shit.
            // Use `run_me` instead.
            // `allow_multiple_instances` in `flutter/windows/runner/main.cpp` allows only one instance without args.
            crate::run_me::<&str>(vec![]).ok();
        }
        #[cfg(target_os = "linux")]
        {
            // Do not use "xdg-open", it won't read the config.
            if crate::dbus::invoke_new_connection(crate::get_uri_prefix()).is_err() {
                if let Ok(task) = crate::run_me::<&str>(vec![]) {
                    crate::server::CHILD_PROCESS.lock().unwrap().push(task);
                }
            }
        }
    };

    #[cfg(windows)]
    std::thread::spawn(move || start_query_session_count(ipc_sender));
    #[cfg(windows)]
    let mut last_click = std::time::Instant::now();
    #[cfg(target_os = "macos")]
    {
        use tao::platform::macos::EventLoopExtMacOS;
        event_loop.set_activation_policy(tao::platform::macos::ActivationPolicy::Accessory);
    }
    event_loop.run(move |event, _, control_flow| {
        *control_flow = ControlFlow::WaitUntil(
            std::time::Instant::now() + std::time::Duration::from_millis(100),
        );

        if let tao::event::Event::NewEvents(tao::event::StartCause::Init) = event {
            // for fixing https://github.com/rustdesk/rustdesk/discussions/10210#discussioncomment-14600745
            // so we start tray, but not to show it
            if crate::ui_interface::get_builtin_option(keys::OPTION_HIDE_TRAY) == "Y" {
                return;
            }
            // We create the icon once the event loop is actually running
            // to prevent issues like https://github.com/tauri-apps/tray-icon/issues/90
            _tray_icon = create_tray(0);
            #[cfg(windows)]
            {
                next_tray_creation = Instant::now() + Duration::from_secs(1);
            }

            // We have to request a redraw here to have the icon actually show up.
            // Tao only exposes a redraw method on the Window so we use core-foundation directly.
            #[cfg(target_os = "macos")]
            unsafe {
                use core_foundation::runloop::{CFRunLoopGetMain, CFRunLoopWakeUp};

                let rl = CFRunLoopGetMain();
                CFRunLoopWakeUp(rl);
            }
        }

        if let Ok(event) = menu_channel.try_recv() {
            if let Some(quit_i) = &quit_i {
                if event.id == quit_i.id() {
                    /* failed in windows, seems no permission to check system process
                    if !crate::check_process("--server", false) {
                        *control_flow = ControlFlow::Exit;
                        return;
                    }
                    */
                    // Remove the icon first: on success `uninstall_service()` ends
                    // this process with `std::process::exit`, which skips the
                    // destructor that would remove it, leaving a ghost icon behind.
                    #[cfg(windows)]
                    let _ = _tray_icon.as_mut().map(|t| t.set_visible(false));
                    if !crate::platform::uninstall_service(false, false) {
                        *control_flow = ControlFlow::Exit;
                    }
                    // Still alive, so stopping the service failed or was cancelled
                    // in the UAC prompt. Show the icon again.
                    #[cfg(windows)]
                    let _ = _tray_icon.as_mut().map(|t| t.set_visible(true));
                } else if event.id == open_i.id() {
                    open_func();
                }
            } else if event.id == open_i.id() {
                open_func();
            }
        }

        if let Ok(_event) = tray_channel.try_recv() {
            #[cfg(target_os = "windows")]
            match _event {
                TrayEvent::Click {
                    button,
                    button_state,
                    ..
                } => {
                    if button == tray_icon::MouseButton::Left
                        && button_state == tray_icon::MouseButtonState::Up
                    {
                        if last_click.elapsed() < std::time::Duration::from_secs(1) {
                            return;
                        }
                        open_func();
                        last_click = std::time::Instant::now();
                    }
                }
                _ => {}
            }
        }

        #[cfg(windows)]
        {
            loop {
                match ipc_receiver.try_recv() {
                    Ok(status) => latest_status = status,
                    Err(std::sync::mpsc::TryRecvError::Empty) => break,
                    Err(std::sync::mpsc::TryRecvError::Disconnected) => {
                        latest_status = None;
                        break;
                    }
                }
            }
            let now = Instant::now();
            let count = latest_status
                .filter(|status| status.is_fresh(now))
                .map_or(0, |status| status.count);
            if !should_show_tray(latest_status, now) {
                // Dropping the icon also prevents Explorer from restoring it on restart.
                _tray_icon = None;
                next_tray_creation = now;
            } else if let Some(tray) = _tray_icon.as_mut() {
                if count != last_tooltip_count && tray.set_tooltip(Some(tooltip(count))).is_ok() {
                    last_tooltip_count = count;
                }
            } else if now >= next_tray_creation {
                _tray_icon = create_tray(count);
                last_tooltip_count = count;
                next_tray_creation = now + Duration::from_secs(1);
            }
        }
    });
}

#[cfg(windows)]
#[tokio::main(flavor = "current_thread")]
async fn start_query_session_count(sender: std::sync::mpsc::Sender<Option<TrayStatus>>) {
    let supports_idle_hiding =
        cfg!(feature = "flutter") && crate::platform::windows::is_cur_exe_the_installed();
    loop {
        if let Ok(mut c) = crate::ipc::connect(1000, "").await {
            let mut previous_idle = false;
            loop {
                let hide_when_idle = supports_idle_hiding
                    && LocalConfig::get_option_from_file(HIDE_TRAY_WHEN_IDLE) == "Y";
                let result = tokio::time::timeout(Duration::from_millis(450), async {
                    let can_hide = if hide_when_idle {
                        c.send(&Data::Config(("hide_cm".to_owned(), None)))
                            .await
                            .ok()?;
                        match c.next().await.ok()? {
                            Some(Data::Config((name, value))) if name == "hide_cm" => {
                                // The server omits this value when hiding the CM is unavailable.
                                matches!(value.as_deref(), None | Some("false"))
                            }
                            _ => return None,
                        }
                    } else {
                        false
                    };
                    c.send(&Data::ControlledSessionCount(0)).await.ok()?;
                    let Some(Data::ControlledSessionCount(count)) = c.next().await.ok()? else {
                        return None;
                    };
                    Some((count, can_hide))
                })
                .await;
                let Ok(Some((count, can_hide))) = result else {
                    break;
                };
                let idle = count == 0 && can_hide;
                let status = TrayStatus {
                    count,
                    can_hide: idle && previous_idle,
                    observed_at: Instant::now(),
                };
                if sender.send(Some(status)).is_err() {
                    return;
                }
                previous_idle = idle;
                tokio::time::sleep(Duration::from_millis(350)).await;
            }
        }
        if sender.send(None).is_err() {
            return;
        }
        tokio::time::sleep(Duration::from_secs(1)).await;
    }
}

fn load_icon_from_asset() -> Option<image::DynamicImage> {
    let Some(path) = std::env::current_exe().map_or(None, |x| x.parent().map(|x| x.to_path_buf()))
    else {
        return None;
    };
    #[cfg(target_os = "macos")]
    let path = path.join("../Frameworks/App.framework/Resources/flutter_assets/assets/icon.png");
    #[cfg(windows)]
    let path = path.join(r"data\flutter_assets\assets\icon.png");
    #[cfg(target_os = "linux")]
    let path = path.join(r"data/flutter_assets/assets/icon.png");
    if path.exists() {
        if let Ok(image) = image::open(path) {
            return Some(image);
        }
    }
    None
}

#[cfg(all(test, windows))]
mod tests {
    use super::*;

    #[test]
    fn hides_only_when_the_host_confirms_idle_and_the_option_allows_it() {
        let now = Instant::now();
        let idle = TrayStatus {
            count: 0,
            can_hide: true,
            observed_at: now,
        };

        assert!(!should_show_tray(Some(idle), now));
        assert!(should_show_tray(
            Some(TrayStatus {
                can_hide: false,
                ..idle
            }),
            now
        ));
        assert!(should_show_tray(
            Some(TrayStatus { count: 1, ..idle }),
            now
        ));
    }

    #[test]
    fn shows_the_tray_when_the_host_is_unknown_or_the_last_read_has_expired() {
        let now = Instant::now();
        let stale = TrayStatus {
            count: 0,
            can_hide: true,
            observed_at: now - TRAY_STATUS_MAX_AGE,
        };

        assert!(should_show_tray(None, now));
        assert!(should_show_tray(Some(stale), now));
    }
}
