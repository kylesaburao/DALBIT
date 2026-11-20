//! A function's code by the line its definition starts on, read from the module's text by its layout: Kit's modules
//! are StyLua-formatted, so a function's body lines are indented past its first line and its closing `end` is the
//! first line after them back at the first line's depth; a function closed on its first line is that line alone.
//! Comment-only lines are dropped and every run of whitespace, line breaks included, reads as one space, so the code
//! compares apart from where it sits and how StyLua wraps it there.
//!
//! A function's code is its own text: a local it reads from around it is compared only through the values that read
//! it too, so a local read by function bodies alone can change unseen (which_suites' README says so).

/// Luau's comment mark.
const COMMENT: &str = "--";
/// The word that closes a function.
const END: &str = "end";

/// A line's depth: its leading whitespace's length.
fn depth(line: &str) -> usize {
    line.len() - line.trim_start().len()
}

/// The code of the function whose definition starts on `line` (from 1) of `text`, or None past the text's end.
pub fn code_at(text: &str, line: usize) -> Option<String> {
    let lines: Vec<&str> = text.lines().collect();
    let first = *lines.get(line.checked_sub(1)?)?;
    let top = depth(first);
    let mut taken = vec![first];
    for next in &lines[line..] {
        let trimmed = next.trim();
        if trimmed.is_empty() || depth(next) > top {
            taken.push(next);
            continue;
        }
        if trimmed.starts_with(END) && taken.len() > 1 {
            taken.push(next);
        }
        break;
    }
    let words: Vec<&str> = taken
        .iter()
        .filter(|l| !l.trim_start().starts_with(COMMENT))
        .flat_map(|l| l.split_whitespace())
        .collect();
    Some(words.join(" "))
}

#[cfg(test)]
mod tests {
    use super::code_at;

    #[test]
    fn a_body_runs_to_its_end_and_reads_the_same_wherever_it_sits() {
        let here = "local x = 1\n\tbox = function()\n\t\t-- a note\n\t\treturn x\n\n\tend,\n\tnext = 2,\n";
        let moved = "\t\tbox = function()\n\t\t\treturn\n\t\t\t\tx\n\t\tend,\n\t\tnext = 2,\n";
        assert_eq!(code_at(here, 2), Some("box = function() return x end,".to_owned()));
        assert_eq!(code_at(here, 2), code_at(moved, 1));
    }

    #[test]
    fn a_function_on_one_line_is_that_line() {
        let text = "\tf = function(b) return b end,\n\tend_time = 3,\n";
        assert_eq!(code_at(text, 1), Some("f = function(b) return b end,".to_owned()));
        assert_eq!(code_at(text, 9), None);
    }
}
