use thiserror::Error;

/// CoT 解析與驗證錯誤。
#[derive(Debug, Error, PartialEq)]
pub enum CotError {
    #[error("XML 格式錯誤：{0}")]
    Xml(String),
    #[error("找不到 <event> 根元素")]
    MissingEvent,
    #[error("<event> 缺少必要屬性：{0}")]
    MissingAttribute(&'static str),
    #[error("找不到 <point> 元素")]
    MissingPoint,
    #[error("屬性 {name} 的值無效：{value}")]
    InvalidValue { name: &'static str, value: String },
}

impl From<quick_xml::Error> for CotError {
    fn from(e: quick_xml::Error) -> Self {
        CotError::Xml(e.to_string())
    }
}

impl From<quick_xml::events::attributes::AttrError> for CotError {
    fn from(e: quick_xml::events::attributes::AttrError) -> Self {
        CotError::Xml(e.to_string())
    }
}
