//! A container's children: list items by index, map entries and struct fields by key.

use serde::Serialize;
use serde::ser::{
    SerializeMap, SerializeSeq, SerializeStruct, SerializeStructVariant, SerializeTuple, SerializeTupleStruct,
};

use super::{Compound, FlatError, KeyText, unsupported};

impl SerializeSeq for Compound<'_> {
    type Ok = ();
    type Error = FlatError;
    fn serialize_element<T: Serialize + ?Sized>(&mut self, v: &T) -> Result<(), FlatError> {
        self.item(v)
    }
    fn end(self) -> Result<(), FlatError> {
        Compound::end(self)
    }
}

impl SerializeTuple for Compound<'_> {
    type Ok = ();
    type Error = FlatError;
    fn serialize_element<T: Serialize + ?Sized>(&mut self, v: &T) -> Result<(), FlatError> {
        self.item(v)
    }
    fn end(self) -> Result<(), FlatError> {
        Compound::end(self)
    }
}

impl SerializeTupleStruct for Compound<'_> {
    type Ok = ();
    type Error = FlatError;
    fn serialize_field<T: Serialize + ?Sized>(&mut self, v: &T) -> Result<(), FlatError> {
        self.item(v)
    }
    fn end(self) -> Result<(), FlatError> {
        Compound::end(self)
    }
}

impl SerializeMap for Compound<'_> {
    type Ok = ();
    type Error = FlatError;
    fn serialize_key<T: Serialize + ?Sized>(&mut self, key: &T) -> Result<(), FlatError> {
        self.key = Some(key.serialize(KeyText)?);
        Ok(())
    }
    fn serialize_value<T: Serialize + ?Sized>(&mut self, v: &T) -> Result<(), FlatError> {
        let key = self
            .key
            .take()
            .ok_or_else(|| unsupported("a map value without its key"))?;
        self.entry(&key, v)
    }
    fn end(self) -> Result<(), FlatError> {
        Compound::end(self)
    }
}

impl SerializeStruct for Compound<'_> {
    type Ok = ();
    type Error = FlatError;
    fn serialize_field<T: Serialize + ?Sized>(&mut self, key: &'static str, v: &T) -> Result<(), FlatError> {
        self.field(key, v)
    }
    fn end(self) -> Result<(), FlatError> {
        Compound::end(self)
    }
}

impl SerializeStructVariant for Compound<'_> {
    type Ok = ();
    type Error = FlatError;
    fn serialize_field<T: Serialize + ?Sized>(&mut self, key: &'static str, v: &T) -> Result<(), FlatError> {
        self.field(key, v)
    }
    fn end(self) -> Result<(), FlatError> {
        Compound::end(self)
    }
}
