use super::workspace::lines;
use safer_ffi::prelude::*;
use std::{cell::RefCell, sync::Arc, thread};
use windows::{
    ApplicationModel::DataTransfer::{DataPackage, DataRequest, DataRequestedEventArgs, DataTransferManager},
    Foundation::{TypedEventHandler, Uri},
    Storage::{IStorageItem, StorageFile},
    core::{HSTRING, Interface, Ref, Result},
};
use windows_collections::IIterable;
use winsafe::HWND;

type Reply = extern "C" fn(u32, bool);

struct Content {
    title: String,
    text: String,
    link: String,
    files: Vec<String>,
}

thread_local! {
    static ASKED: RefCell<Option<(DataTransferManager, i64)>> = const { RefCell::new(None) };
}

fn item(path: &String) -> Result<Option<IStorageItem>> {
    StorageFile::GetFileFromPathAsync(&HSTRING::from(path))?.join()?.cast().map(Some)
}

fn fill(data: &DataPackage, content: &Content) -> Result<()> {
    data.Properties()?.SetTitle(&HSTRING::from(&content.title))?;
    if !content.text.is_empty() {
        data.SetText(&HSTRING::from(&content.text))?;
    }
    if !content.link.is_empty() {
        data.SetWebLink(&Uri::CreateUri(&HSTRING::from(&content.link))?)?;
    }
    if !content.files.is_empty() {
        let items = content.files.iter().map(item).collect::<Result<Vec<_>>>()?;
        data.SetStorageItemsReadOnly(&IIterable::from(items))?;
    }
    Ok(())
}

fn answer(request: &DataRequest, content: &Content, id: u32, reply: Reply) -> Result<()> {
    let data = request.Data()?;
    data.ShareCompleted(&TypedEventHandler::new(move |_, _| {
        reply(id, true);
        Ok(())
    }))?;
    data.ShareCanceled(&TypedEventHandler::new(move |_, _| {
        reply(id, false);
        Ok(())
    }))?;
    fill(&data, content)
}

fn show(window: u64, content: Content, id: u32, reply: Reply) -> Result<()> {
    if let Some((manager, asked)) = ASKED.take() {
        let _ = manager.RemoveDataRequested(asked);
    }
    let content = Arc::new(content);
    let manager = loom_win32_shell::share_manager(window)?;
    let asked = manager.DataRequested(&TypedEventHandler::new(move |_, event: Ref<DataRequestedEventArgs>| {
        let request = event.ok()?.Request()?;
        let (deferral, content) = (request.GetDeferral()?, content.clone());
        thread::spawn(move || {
            if let Err(error) = answer(&request, &content, id, reply) {
                let _ = request.FailWithDisplayText(&HSTRING::from(error.message()));
                reply(id, false);
            }
            deferral.Complete()
        });
        Ok(())
    }))?;
    ASKED.set(Some((manager, asked)));
    loom_win32_shell::show_share(window)
}

#[ffi_export]
pub fn loom_share_show(
    id: u32,
    window: u64,
    title: char_p::Ref<'_>,
    text: char_p::Ref<'_>,
    link: char_p::Ref<'_>,
    files: char_p::Ref<'_>,
    reply: extern "C" fn(u32, bool),
) -> bool {
    let front = HWND::GetForegroundWindow().map_or(0, |front| front.ptr() as u64);
    let content = Content { title: title.to_string(), text: text.to_string(), link: link.to_string(), files: lines(files.to_str()) };
    (window == 0 || window == front) && show(front, content, id, reply).is_ok()
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::{env, fs, process};

    fn content(link: &str, files: &[&str]) -> Content {
        Content { title: "Title".into(), text: "Text 👋".into(), link: link.into(), files: files.iter().map(|path| path.to_string()).collect() }
    }

    #[test]
    fn text_links_and_files_reach_the_package() {
        let path = env::temp_dir().join(format!("loom-{}-東京 #1.txt", process::id()));
        fs::write(&path, "file").unwrap();
        let data = DataPackage::new().unwrap();
        let filled = fill(&data, &content("https://telegram.org/blog?a=1#b", &[path.to_str().unwrap()]));
        let view = data.GetView().unwrap();
        let items = view.GetStorageItemsAsync().and_then(|items| items.join());
        fs::remove_file(&path).unwrap();
        filled.unwrap();
        assert_eq!(view.Properties().unwrap().Title().unwrap(), "Title");
        assert_eq!(view.GetTextAsync().unwrap().join().unwrap(), "Text 👋");
        assert_eq!(view.GetWebLinkAsync().unwrap().join().unwrap().AbsoluteUri().unwrap(), "https://telegram.org/blog?a=1#b");
        let paths: Vec<_> = items.unwrap().into_iter().map(|item| item.Path().unwrap().to_string()).collect();
        assert_eq!(paths, [path.to_str().unwrap()]);
    }

    #[test]
    fn a_missing_file_a_bad_link_and_a_foreign_window_are_refused() {
        extern "C" fn reply(_: u32, _: bool) {}
        let data = DataPackage::new().unwrap();
        assert!(fill(&data, &content("", &[r"C:\loom-missing\file.txt"])).is_err());
        assert!(fill(&data, &content("telegram.org", &[])).is_err());
        assert!(show(HWND::GetDesktopWindow().ptr() as u64, content("", &[]), 1, reply).is_err());
    }
}
