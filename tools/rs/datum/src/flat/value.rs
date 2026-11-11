//! The serializer at one path: a leaf's line, or a container opened for its children.

use serde::Serialize;
use serde::ser::{Impossible, Serializer};

use super::{Compound, Flat, FlatError, Leaf, VARIANT_KEY, unsupported};

impl<'a> Serializer for Flat<'a> {
    type Ok = ();
    type Error = FlatError;
    type SerializeSeq = Compound<'a>;
    type SerializeTuple = Compound<'a>;
    type SerializeTupleStruct = Compound<'a>;
    type SerializeTupleVariant = Impossible<(), FlatError>;
    type SerializeMap = Compound<'a>;
    type SerializeStruct = Compound<'a>;
    type SerializeStructVariant = Compound<'a>;

    fn serialize_bool(self, v: bool) -> Result<(), FlatError> {
        self.leaf(Leaf::Bool(v))
    }
    fn serialize_i8(self, v: i8) -> Result<(), FlatError> {
        self.serialize_i64(i64::from(v))
    }
    fn serialize_i16(self, v: i16) -> Result<(), FlatError> {
        self.serialize_i64(i64::from(v))
    }
    fn serialize_i32(self, v: i32) -> Result<(), FlatError> {
        self.serialize_i64(i64::from(v))
    }
    fn serialize_u8(self, v: u8) -> Result<(), FlatError> {
        self.serialize_u64(u64::from(v))
    }
    fn serialize_u16(self, v: u16) -> Result<(), FlatError> {
        self.serialize_u64(u64::from(v))
    }
    fn serialize_u32(self, v: u32) -> Result<(), FlatError> {
        self.serialize_u64(u64::from(v))
    }
    fn serialize_f32(self, v: f32) -> Result<(), FlatError> {
        self.serialize_f64(f64::from(v))
    }
    fn serialize_i64(self, v: i64) -> Result<(), FlatError> {
        self.leaf(Leaf::Int(i128::from(v)))
    }
    fn serialize_u64(self, v: u64) -> Result<(), FlatError> {
        self.leaf(Leaf::Int(i128::from(v)))
    }
    fn serialize_f64(self, v: f64) -> Result<(), FlatError> {
        self.leaf(Leaf::Float(v))
    }
    fn serialize_char(self, v: char) -> Result<(), FlatError> {
        self.leaf(Leaf::Str(v.to_string()))
    }
    fn serialize_str(self, v: &str) -> Result<(), FlatError> {
        self.leaf(Leaf::Str(v.to_owned()))
    }
    fn serialize_bytes(self, _: &[u8]) -> Result<(), FlatError> {
        Err(unsupported("bytes"))
    }
    fn serialize_none(self) -> Result<(), FlatError> {
        self.leaf(Leaf::None)
    }
    fn serialize_some<T: Serialize + ?Sized>(self, v: &T) -> Result<(), FlatError> {
        v.serialize(self)
    }
    fn serialize_unit(self) -> Result<(), FlatError> {
        self.leaf(Leaf::None)
    }
    fn serialize_unit_struct(self, _: &'static str) -> Result<(), FlatError> {
        self.leaf(Leaf::None)
    }
    fn serialize_unit_variant(self, _: &'static str, _: u32, variant: &'static str) -> Result<(), FlatError> {
        self.leaf(Leaf::Str(variant.to_owned()))
    }
    fn serialize_newtype_struct<T: Serialize + ?Sized>(self, _: &'static str, v: &T) -> Result<(), FlatError> {
        v.serialize(self)
    }
    fn serialize_newtype_variant<T: Serialize + ?Sized>(
        self,
        _: &'static str,
        _: u32,
        _: &'static str,
        _: &T,
    ) -> Result<(), FlatError> {
        Err(unsupported("an externally tagged newtype variant"))
    }
    fn serialize_seq(self, _: Option<usize>) -> Result<Compound<'a>, FlatError> {
        Ok(self.open(Leaf::List(0)))
    }
    fn serialize_tuple(self, _: usize) -> Result<Compound<'a>, FlatError> {
        Ok(self.open(Leaf::List(0)))
    }
    fn serialize_tuple_struct(self, _: &'static str, _: usize) -> Result<Compound<'a>, FlatError> {
        Ok(self.open(Leaf::List(0)))
    }
    fn serialize_tuple_variant(
        self,
        _: &'static str,
        _: u32,
        _: &'static str,
        _: usize,
    ) -> Result<Self::SerializeTupleVariant, FlatError> {
        Err(unsupported("an externally tagged tuple variant"))
    }
    fn serialize_map(self, _: Option<usize>) -> Result<Compound<'a>, FlatError> {
        Ok(self.open(Leaf::Map(Vec::new())))
    }
    fn serialize_struct(self, _: &'static str, _: usize) -> Result<Compound<'a>, FlatError> {
        Ok(self.open(Leaf::Map(Vec::new())))
    }
    fn serialize_struct_variant(
        self,
        _: &'static str,
        _: u32,
        variant: &'static str,
        _: usize,
    ) -> Result<Compound<'a>, FlatError> {
        let mut map = self.open(Leaf::Map(Vec::new()));
        map.entry(VARIANT_KEY, variant)?;
        Ok(map)
    }
}
