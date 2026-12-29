package com.example.urban.service;

import java.io.IOException;
import java.nio.file.Path;

/** Online storage for photos. Without one, photos stay in the upload folder on this machine. */
public interface PhotoCloud {

    void upload(String fileName, String contentType, Path photo) throws IOException;

    /** Returns false when there is no such photo. */
    boolean download(String fileName, Path target) throws IOException;

    void delete(String fileName) throws IOException;
}
