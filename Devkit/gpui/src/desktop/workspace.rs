use super::dialogs::emit;
use gpui::App;
use safer_ffi::prelude::*;
use std::{cell::Cell, collections::HashMap, thread};
use winsafe::{CoInitializeEx, co};

thread_local! {
    static SLEEPING: Cell<Option<extern "C" fn(bool)>> = const { Cell::new(None) };
}

fn lines(paths: &str) -> Vec<String> {
    paths.split('\n').filter(|path| !path.is_empty()).map(str::to_owned).collect()
}

fn worker(work: impl FnOnce() + Send + 'static) -> bool {
    let run = || {
        let _apartment = CoInitializeEx(co::COINIT::APARTMENTTHREADED | co::COINIT::DISABLE_OLE1DDE);
        work();
    };
    thread::Builder::new().name("loom-shell".into()).spawn(run).is_ok()
}

fn recycle(paths: &[String]) -> (Vec<String>, bool) {
    let mut seen = HashMap::new();
    let moved: Vec<_> = paths.iter().filter_map(|path| seen.entry(path).or_insert_with(|| loom_win32_shell::recycle(path).ok()).clone()).collect();
    let all = moved.len() == paths.len();
    (moved, all)
}

pub fn watch(cx: &mut App) {
    let report = |sleeping| move |_: &mut App| {
        if let Some(changed) = SLEEPING.get() {
            changed(sleeping);
        }
    };
    cx.on_system_sleep(report(true)).detach();
    cx.on_system_wake(report(false)).detach();
}

#[ffi_export]
pub fn loom_workspace_observe(sleeping: extern "C" fn(bool)) {
    SLEEPING.set(Some(sleeping));
}

#[ffi_export]
pub fn loom_workspace_reveal(folder: char_p::Ref<'_>, paths: char_p::Ref<'_>) -> bool {
    loom_win32_shell::reveal(folder.to_str(), &lines(paths.to_str()))
}

#[ffi_export]
pub fn loom_workspace_recycle(id: u32, paths: char_p::Ref<'_>, event: extern "C" fn(u32, u32, char_p::Raw)) -> bool {
    let paths = lines(paths.to_str());
    worker(move || {
        let (moved, all) = recycle(&paths);
        for path in &moved {
            emit(event, id, 0, path);
        }
        emit(event, id, if all { 1 } else { 2 }, "");
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::{env, fs, os::windows::fs::OpenOptionsExt, path::Path, process, sync::mpsc};

    fn file(name: &str) -> String {
        let path = env::temp_dir().join(format!("loom-{}-{name}", process::id()));
        fs::write(&path, name).unwrap();
        path.to_str().unwrap().to_owned()
    }

    fn moved(files: Vec<String>) -> (Vec<String>, bool) {
        let (send, moved) = mpsc::channel();
        assert!(worker(move || send.send(recycle(&files)).unwrap()));
        moved.recv().unwrap()
    }

    fn purge(path: &str) {
        fs::remove_file(path).unwrap();
        let (folder, name) = path.rsplit_once('\\').unwrap();
        fs::remove_file(format!(r"{folder}\{}", name.replacen("$R", "$I", 1))).unwrap();
    }

    #[test]
    fn recycled_files_leave_their_folder_and_keep_their_contents() {
        let files = [file("one #1.txt"), file("два.txt")];
        let (moved, all) = moved([files.clone(), files.clone()].concat());
        assert!(all);
        assert_eq!(moved[..2], moved[2..]);
        for (from, to) in files.iter().zip(&moved) {
            assert!(!Path::new(from).exists());
            assert!(to.to_uppercase().contains(r"\$RECYCLE.BIN\") && from.ends_with(&fs::read_to_string(to).unwrap()));
            purge(to);
        }
    }

    #[test]
    fn a_file_that_cannot_move_is_reported_and_the_others_still_move() {
        let (busy, free) = (file("busy.txt"), file("free.txt"));
        let open = fs::OpenOptions::new().read(true).share_mode(0).open(&busy).unwrap();
        let (moved, all) = moved(vec![format!("{busy}.missing"), busy.clone(), free.clone()]);
        drop(open);
        assert!(!all);
        assert_eq!(moved.len(), 1);
        assert!(Path::new(&busy).exists() && !Path::new(&free).exists());
        fs::remove_file(busy).unwrap();
        purge(&moved[0]);
    }

    #[test]
    fn a_name_with_a_trailing_dot_does_not_recycle_its_neighbour() {
        let plain = file("dotted");
        let dotted = format!("{plain}.");
        fs::write(format!(r"\\?\{dotted}"), "dot").unwrap();
        assert_eq!(moved(vec![dotted.clone()]), (vec![], false));
        assert!(Path::new(&plain).exists());
        fs::remove_file(format!(r"\\?\{dotted}")).unwrap();
        fs::remove_file(plain).unwrap();
    }

    #[test]
    fn a_file_on_a_network_share_stays() {
        let local = file("shared.txt");
        let shared = format!(r"\\localhost\{}", local.replacen(':', "$", 1));
        if Path::new(&shared).exists() {
            assert_eq!(moved(vec![shared]), (vec![], false));
        }
        fs::remove_file(local).unwrap();
    }
}
