//  ContentView.swift
//  GeolocalizacionBasic
// Conectando a git y push
import SwiftUI
import SwiftData
import MapKit
import CoreLocation
import Combine
import RealityKit

// ---------------------------------------------------------
// 1. EL GERENTE DEL GPS (Con Brújula y Radar de alta precisión)
// ---------------------------------------------------------
class LocationManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    
    @Published var userLocation: CLLocation?
    @Published var distanceToTarget: Double = .infinity
    @Published var showAR: Bool = false
    @Published var angleToTarget: Double = 0 // Ángulo hacia la pista
    @Published var heading: Double = 0       // Hacia dónde mira el iPad

    var secretTarget: CLLocation?

    override init() {
        super.init()
        manager.delegate = self
        
        // OPTIMIZACIÓN: Máxima precisión y actualización constante
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = kCLDistanceFilterNone
        
        manager.requestWhenInUseAuthorization()
        manager.startUpdatingLocation()
        manager.startUpdatingHeading() // Encendemos la brújula
    }
    
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        self.userLocation = location
        
        if secretTarget == nil {
            // Creamos la pista a unos 20 metros al Norte
            let offsetLat = location.coordinate.latitude + 0.00008
            secretTarget = CLLocation(latitude: offsetLat, longitude: location.coordinate.longitude)
        }
        
        if let target = secretTarget {
            self.distanceToTarget = location.distance(from: target)
            
            // LA REGLA: A menos de 5 metros, se enciende la cámara AR
            self.showAR = (self.distanceToTarget < 5.0)
            
            // Calculamos el ángulo hacia la pista
            self.angleToTarget = calcularAngulo(desde: location, hacia: target)
        }
    }
    
    // Escucha la brújula interna del iPad
    func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        self.heading = newHeading.trueHeading
    }
    
    // Matemáticas de navegación espacial
    func calcularAngulo(desde: CLLocation, hacia: CLLocation) -> Double {
        let lat1 = desde.coordinate.latitude * .pi / 180
        let lon1 = desde.coordinate.longitude * .pi / 180
        let lat2 = hacia.coordinate.latitude * .pi / 180
        let lon2 = hacia.coordinate.longitude * .pi / 180
        let dLon = lon2 - lon1
        let y = sin(dLon) * cos(lat2)
        let x = cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(dLon)
        return atan2(y, x) * 180 / .pi
    }
}

// ---------------------------------------------------------
// 2. LA PANTALLA PRINCIPAL (El cruce de ambos mundos)
// ---------------------------------------------------------
struct ContentView: View {
    @StateObject private var locationManager = LocationManager()

    var body: some View {
        ZStack(alignment: .top) {
            Map(initialPosition: .userLocation(fallback: .automatic)) {
                UserAnnotation()
                if let target = locationManager.secretTarget {
                    Marker("Pista", coordinate: target.coordinate).tint(.red)
                }
            }
            .edgesIgnoringSafeArea(.all)
            
            if !locationManager.showAR {
                VStack(spacing: 15) {
                    // FLECHA
                    Image(systemName: "arrow.up.circle.fill")
                        .resizable()
                        .frame(width: 80, height: 80)
                        .foregroundColor(.blue)
                        .rotationEffect(.degrees(locationManager.angleToTarget - locationManager.heading))
                    
                    Text("\(String(format: "%.1f", locationManager.distanceToTarget)) m")
                        .font(.system(size: 45, weight: .bold, design: .rounded))
                        .padding(.horizontal)
                        .background(Color.white.opacity(0.8))
                        .cornerRadius(10)
                }
                .padding(.top, 60)
                
                // --- NUEVO: PANEL DE COORDENADAS PARA DETECTIVE ---
                VStack {
                    Spacer()
                    VStack(alignment: .leading, spacing: 5) {
                        Text("TU UBICACIÓN:")
                            .font(.caption).bold()
                        Text("Lat: \(locationManager.userLocation?.coordinate.latitude ?? 0, specifier: "%.6f")")
                        Text("Lon: \(locationManager.userLocation?.coordinate.longitude ?? 0, specifier: "%.6f")")
                        
                        Divider().background(Color.white)
                        
                        Text("DESTINO (PISTA):")
                            .font(.caption).bold()
                        Text("Lat: \(locationManager.secretTarget?.coordinate.latitude ?? 0, specifier: "%.6f")")
                        Text("Lon: \(locationManager.secretTarget?.coordinate.longitude ?? 0, specifier: "%.6f")")
                    }
                    .font(.system(.footnote, design: .monospaced))
                    .foregroundColor(.green)
                    .padding()
                    .background(Color.black.opacity(0.8))
                    .cornerRadius(10)
                    .padding(.bottom, 30)
                }
            }
            
            if locationManager.showAR {
                VisorAR()
            }
        }
    }
}

// ---------------------------------------------------------
// 3. TU CÓDIGO DE REALIDAD AUMENTADA
// ---------------------------------------------------------
struct VisorAR: View {
    var body: some View {
        ZStack {
            RealityView { content in
                let model = Entity()
                let mesh = MeshResource.generateBox(size: 0.1, cornerRadius: 0.005)
                let material = SimpleMaterial(color: .yellow, roughness: 0.15, isMetallic: true)
                
                model.components.set(ModelComponent(mesh: mesh, materials: [material]))
                model.position = [0, 0.05, 0]

                let anchor = AnchorEntity(.plane(.horizontal, classification: .any, minimumBounds: SIMD2<Float>(0.2, 0.2)))
                anchor.addChild(model)
                content.add(anchor)
                
                content.camera = .spatialTracking
            }
            .edgesIgnoringSafeArea(.all)
            
            VStack {
                Text("¡Pista encontrada! Busca en el suelo.")
                    .font(.title2)
                    .bold()
                    .foregroundColor(.white)
                    .padding()
                    .background(Color.black.opacity(0.7))
                    .cornerRadius(15)
                    .padding(.top, 50)
                Spacer()
            }
        }
    }
}

#Preview {
    ContentView()
}
