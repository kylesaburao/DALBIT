//! A ported value as the exporter sees it: a number, or a sequence (a Python tuple or list, nested) of values.
//! [`ToValue`] turns the constants' Rust shapes (a [`Num`], arrays, `Vec`s and tuples of them) into one.

use crate::num::Num;

/// A number or a (nested) sequence of numbers.
#[derive(Clone, Debug, PartialEq)]
pub enum Value {
    /// A number.
    Num(Num),
    /// A tuple or list (the export writes both alike).
    Seq(Vec<Value>),
}

/// A constant's shape as a [`Value`].
pub trait ToValue {
    /// The value.
    fn to_value(&self) -> Value;
}

impl ToValue for Num {
    fn to_value(&self) -> Value {
        Value::Num(*self)
    }
}

impl<T: ToValue> ToValue for [T] {
    fn to_value(&self) -> Value {
        Value::Seq(self.iter().map(ToValue::to_value).collect())
    }
}

impl<T: ToValue, const N: usize> ToValue for [T; N] {
    fn to_value(&self) -> Value {
        self.as_slice().to_value()
    }
}

impl<T: ToValue> ToValue for Vec<T> {
    fn to_value(&self) -> Value {
        self.as_slice().to_value()
    }
}

impl<T: ToValue + ?Sized> ToValue for &T {
    fn to_value(&self) -> Value {
        (**self).to_value()
    }
}

/// Implements [`ToValue`] for a tuple of the given element type names.
macro_rules! tuple_value {
    ($($t:ident $i:tt),+) => {
        impl<$($t: ToValue),+> ToValue for ($($t,)+) {
            fn to_value(&self) -> Value {
                Value::Seq(vec![$(self.$i.to_value()),+])
            }
        }
    };
}

tuple_value!(A 0, B 1);
tuple_value!(A 0, B 1, C 2);
tuple_value!(A 0, B 1, C 2, D 3);
tuple_value!(A 0, B 1, C 2, D 3, E 4);
tuple_value!(A 0, B 1, C 2, D 3, E 4, F 5);
