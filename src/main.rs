use std::io::Read;
use std::os::unix::net::UnixStream;

use glycin_utils::safe_math::SafeConversion;
use glycin_utils::*;
use wsq_codec::{DecodeError, DecodeOptions, Info};

init_main_loader!(WsqLoader);

/// Largest image accepted; decoding peaks at about 8 bytes per pixel.
const MAX_PIXELS: usize = 100_000_000;
/// Largest stream accepted.
const MAX_FILE_SIZE: u64 = 256 * 1024 * 1024;

pub struct WsqLoader {
    data: Vec<u8>,
}

impl LoaderImplementation for WsqLoader {
    fn init(
        mut stream: UnixStream,
        _mime_type: String,
        _details: InitializationDetails,
    ) -> Result<(Self, ImageDetails), ProcessError> {
        let mut data = Vec::new();
        (&mut stream)
            .take(MAX_FILE_SIZE + 1)
            .read_to_end(&mut data)
            .internal_error()?;
        if data.len() as u64 > MAX_FILE_SIZE {
            return Err(ProcessError::expected(&format!(
                "WSQ file larger than {MAX_FILE_SIZE} bytes"
            )));
        }

        let info = wsq_codec::read_info(&data).map_err(decode_error)?;
        let details = image_details(&info)?;
        Ok((Self { data }, details))
    }

    fn frame(&mut self, _frame_request: FrameRequest) -> Result<Frame, ProcessError> {
        let image = decode(&self.data)?;
        let texture = BinaryData::from_data(&image.pixels).expected_error()?;
        Ok(Frame::new(
            image.width.try_u32()?,
            image.height.try_u32()?,
            MemoryFormat::G8,
            texture,
        )?)
    }
}

fn decode(data: &[u8]) -> Result<wsq_codec::Image, ProcessError> {
    let options = DecodeOptions::default().with_max_pixels(Some(MAX_PIXELS));
    wsq_codec::decode_with(data, &options).map_err(decode_error)
}

fn image_details(info: &Info) -> Result<ImageDetails, ProcessError> {
    let pixels = info.width.checked_mul(info.height);
    if pixels.is_none_or(|n| n > MAX_PIXELS) {
        return Err(decode_error(DecodeError::TooLarge {
            width: info.width,
            height: info.height,
            max_pixels: MAX_PIXELS,
        }));
    }

    let mut details = ImageDetails::new(info.width.try_u32()?, info.height.try_u32()?);
    details.info_format_name = Some(String::from("WSQ"));
    details.dimensions_inch = info
        .ppi
        .filter(|&ppi| ppi > 0)
        .map(|ppi| (info.width as f64 / ppi as f64, info.height as f64 / ppi as f64));
    Ok(details)
}

fn decode_error(err: DecodeError) -> ProcessError {
    match err {
        DecodeError::OutOfMemory => ProcessError::out_of_memory(),
        err => ProcessError::expected(&format!("WSQ: {err}")),
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use wsq_codec::EncodeOptions;

    fn sample(width: usize, height: usize, ppi: Option<u32>) -> Vec<u8> {
        let pixels: Vec<u8> = (0..width * height).map(|i| (i * 7 % 251) as u8).collect();
        let options = EncodeOptions::default().with_ppi(ppi);
        wsq_codec::encode(&pixels, width, height, &options).unwrap()
    }

    #[test]
    fn details_with_ppi() {
        let info = wsq_codec::read_info(&sample(250, 400, Some(500))).unwrap();
        let details = image_details(&info).unwrap();
        assert_eq!((details.width, details.height), (250, 400));
        assert_eq!(details.dimensions_inch, Some((0.5, 0.8)));
        assert_eq!(details.info_format_name.as_deref(), Some("WSQ"));
    }

    #[test]
    fn details_without_ppi() {
        let info = wsq_codec::read_info(&sample(100, 100, None)).unwrap();
        assert_eq!(image_details(&info).unwrap().dimensions_inch, None);
    }

    #[test]
    fn decode_matches_header() {
        let image = decode(&sample(300, 200, Some(500))).unwrap();
        assert_eq!((image.width, image.height, image.pixels.len()), (300, 200, 300 * 200));
    }

    #[test]
    fn errors_are_expected_errors() {
        let err = decode(b"not a wsq file").unwrap_err();
        assert!(matches!(err, ProcessError::ExpectedError { .. }), "{err:?}");
        assert!(err.to_string().contains("WSQ"));
        assert!(matches!(
            decode_error(DecodeError::OutOfMemory),
            ProcessError::OutOfMemory { .. }
        ));
    }
}
