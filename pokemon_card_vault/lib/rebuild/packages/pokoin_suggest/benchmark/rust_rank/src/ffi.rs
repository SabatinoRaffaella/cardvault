use crate::{NameRanker, PreparedQuery};
use std::ffi::c_void;
use std::panic::{catch_unwind, AssertUnwindSafe};
use std::ptr;
use std::slice;

const HIT_WIDTH: usize = 4;

/// Caller provides a readable UTF-8 JSON buffer for this call.
#[no_mangle]
pub unsafe extern "C" fn pokoin_ranker_new(rows: *const u8, len: usize) -> *mut c_void {
    if rows.is_null() || len == 0 {
        return ptr::null_mut();
    }
    catch_unwind(|| {
        let rows = unsafe { slice::from_raw_parts(rows, len) };
        let Ok(rows) = serde_json::from_slice(rows) else {
            return ptr::null_mut();
        };
        Box::into_raw(Box::new(NameRanker::new(rows))).cast()
    })
    .unwrap_or(ptr::null_mut())
}

/// Caller owns a live, exclusive handle and valid input/output buffers.
#[no_mangle]
pub unsafe extern "C" fn pokoin_ranker_rank(
    handle: *mut c_void,
    query: *const u8,
    len: usize,
    output: *mut f64,
    capacity: usize,
) -> isize {
    if handle.is_null() || query.is_null() || output.is_null() || len == 0 {
        return -1;
    }
    catch_unwind(AssertUnwindSafe(|| {
        let ranker = unsafe { &mut *handle.cast::<NameRanker>() };
        let bytes = unsafe { slice::from_raw_parts(query, len) };
        let Ok(query) = serde_json::from_slice::<PreparedQuery>(bytes) else {
            return -1;
        };
        let hits = ranker.rank(&query);
        if hits.len() > capacity / HIT_WIDTH {
            return -1;
        }
        let output = unsafe { slice::from_raw_parts_mut(output, hits.len() * HIT_WIDTH) };
        for (row, hit) in output.chunks_exact_mut(HIT_WIDTH).zip(&hits) {
            row.copy_from_slice(&[hit.0 as f64, f64::from(hit.1) / 2.0, u8::from(hit.2).into(), hit.3]);
        }
        hits.len() as isize
    }))
    .unwrap_or(-1)
}

/// Called once after all requests on this handle have finished.
#[no_mangle]
pub unsafe extern "C" fn pokoin_ranker_drop(handle: *mut c_void) {
    if !handle.is_null() {
        drop(unsafe { Box::from_raw(handle.cast::<NameRanker>()) });
    }
}
