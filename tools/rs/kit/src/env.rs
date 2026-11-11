//! Lexical scopes: a persistent list of local bindings, so each `local` starts a new scope as in Luau, and a
//! function keeps exactly the bindings visible where it was defined.

use std::sync::Arc;

/// A binding's index in the heap's `binds`.
pub type BindId = usize;

/// One local binding and the scope it extends.
#[derive(Debug)]
pub struct Bind {
    /// The local's name.
    pub name: String,
    /// Its slot.
    pub id: BindId,
    /// The bindings visible before it.
    pub parent: Env,
}

/// A scope: the innermost binding, or `None` for the module's top (only globals).
pub type Env = Option<Arc<Bind>>;

/// `env` with `name` bound to slot `id`.
pub fn bind(env: &Env, name: &str, id: BindId) -> Env {
    Some(Arc::new(Bind {
        name: name.to_owned(),
        id,
        parent: env.clone(),
    }))
}

/// The slot of the innermost binding of `name` in `env`, or `None` for a global.
pub fn lookup(env: &Env, name: &str) -> Option<BindId> {
    let mut at = env.as_ref();
    while let Some(b) = at {
        if b.name == name {
            return Some(b.id);
        }
        at = b.parent.as_ref();
    }
    None
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn inner_bindings_shadow_and_scopes_persist() {
        let top = bind(&None, "a", 0);
        let inner = bind(&top, "a", 1);
        assert_eq!(lookup(&inner, "a"), Some(1));
        assert_eq!(lookup(&top, "a"), Some(0));
        assert_eq!(lookup(&inner, "b"), None);
    }
}
